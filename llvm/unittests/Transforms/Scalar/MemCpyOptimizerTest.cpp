//===- MemCpyOptimizerTest.cpp - MemCpyOpt tests ----------------------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "llvm/Transforms/Scalar/MemCpyOptimizer.h"
#include "llvm/Analysis/MemorySSA.h"
#include "llvm/Analysis/PostDominators.h"
#include "llvm/AsmParser/Parser.h"
#include "llvm/IR/Dominators.h"
#include "llvm/IR/InstIterator.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/Module.h"
#include "llvm/IR/Verifier.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Support/CommandLine.h"
#include "llvm/Support/SaveAndRestore.h"
#include "llvm/Support/SourceMgr.h"
#include "gtest/gtest.h"

using namespace llvm;

TEST(MemCpyOptimizerTest, VersioningPreservesAnalyses) {
  auto *Threshold = static_cast<cl::opt<unsigned> *>(
      cl::getRegisteredOptions().lookup("inline-memcpy-threshold"));
  ASSERT_NE(Threshold, nullptr);
  SaveAndRestore<unsigned> RestoreThreshold(Threshold->getValue(), 128);

  LLVMContext Ctx;
  SMDiagnostic Error;
  auto M = parseAssemblyString(R"(
    declare void @llvm.memcpy.p0.p0.i64(ptr, ptr, i64, i1)

    define i8 @copy_and_read(ptr %dst, ptr %src, i64 %n) {
    entry:
      call void @llvm.memcpy.p0.p0.i64(ptr %dst, ptr %src, i64 %n, i1 false)
      %v = load i8, ptr %dst
      ret i8 %v
    }

    define i8 @copy_in_loop(ptr %dst, ptr %src, i64 %n, i1 %again) {
    entry:
      br label %loop
    loop:
      call void @llvm.memcpy.p0.p0.i64(ptr %dst, ptr %src, i64 %n, i1 false)
      %v = load i8, ptr %dst
      br i1 %again, label %loop, label %exit
    exit:
      ret i8 %v
    }
  )",
                               Error, Ctx);
  ASSERT_TRUE(M);

  PassBuilder PB(Ctx);
  LoopAnalysisManager LAM;
  FunctionAnalysisManager FAM;
  CGSCCAnalysisManager CGAM;
  ModuleAnalysisManager MAM;
  PB.registerModuleAnalyses(MAM);
  PB.registerCGSCCAnalyses(CGAM);
  PB.registerFunctionAnalyses(FAM);
  PB.registerLoopAnalyses(LAM);
  PB.crossRegisterProxies(LAM, FAM, CGAM, MAM);

  for (Function &F : *M) {
    if (F.isDeclaration())
      continue;
    SCOPED_TRACE(F.getName().str());
    auto &DT = FAM.getResult<DominatorTreeAnalysis>(F);
    auto &PDT = FAM.getResult<PostDominatorTreeAnalysis>(F);
    auto &MSSA = FAM.getResult<MemorySSAAnalysis>(F).getMSSA();

    // Run directly so analysis invalidation cannot hide stale results.
    auto PA = MemCpyOptPass().run(F, FAM);
    EXPECT_TRUE(PA.getChecker<DominatorTreeAnalysis>().preserved());
    EXPECT_TRUE(PA.getChecker<PostDominatorTreeAnalysis>().preserved());
    EXPECT_TRUE(PA.getChecker<MemorySSAAnalysis>().preserved());
    EXPECT_FALSE(verifyFunction(F, &errs()));
    ASSERT_TRUE(DT.verify());
    ASSERT_TRUE(PDT.verify());
    MSSA.verifyMemorySSA(MemorySSA::VerificationLevel::Full);

    // The load must observe the copy from either side of the diamond.
    for (Instruction &I : instructions(F)) {
      if (!isa<LoadInst>(I))
        continue;
      auto *Phi =
          dyn_cast<MemoryPhi>(MSSA.getMemoryAccess(&I)->getDefiningAccess());
      ASSERT_NE(Phi, nullptr);
      EXPECT_EQ(Phi->getBlock(), I.getParent());
      EXPECT_EQ(Phi->getNumIncomingValues(), 2u);
      EXPECT_NE(Phi->getIncomingValue(0), Phi->getIncomingValue(1));
    }
  }
}
