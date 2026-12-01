; RUN: opt -mtriple=aarch64 -mattr=+sve -passes=pre-isel-intrinsic-lowering -S %s | FileCheck %s
; RUN: llc -mtriple=aarch64 -mattr=+sve -verify-machineinstrs %s -o - | FileCheck %s --check-prefix=ASM

; Carry the entire i128 byte count through the full-vector loop. The tail
; count fits in i64 because both incoming paths leave at most one vector.
define void @wide_length(ptr %dst, ptr %src, i128 %len) {
; CHECK-LABEL: define void @wide_length(
; CHECK: [[VSCALE:%.*]] = call i64 @llvm.vscale.i64()
; CHECK: [[VL:%.*]] = mul nuw i64 [[VSCALE]], 16
; CHECK: [[STRIDE:%.*]] = zext i64 [[VL]] to i128
; CHECK: [[ENTER:%.*]] = icmp ugt i128 %len, [[STRIDE]]
; CHECK: br i1 [[ENTER]], label %[[LOOP:.*]], label %[[TAIL:.*]]
; CHECK: [[LOOP]]:
; CHECK: [[COUNT:%.*]] = phi i128 [ %len, %[[PH:.*]] ], [ [[NEXT:%.*]], %[[LOOP]] ]
; CHECK: load <vscale x 16 x i8>, ptr
; CHECK: store <vscale x 16 x i8>
; CHECK: [[NEXT]] = sub nuw i128 [[COUNT]], [[STRIDE]]
; CHECK: [[MORE:%.*]] = icmp ugt i128 [[NEXT]], [[STRIDE]]
; CHECK: br i1 [[MORE]], label %[[LOOP]], label %[[TAIL]]
; CHECK: [[TAIL]]:
; CHECK: [[LEFT:%.*]] = phi i128 [ %len, %[[PH]] ], [ [[NEXT]], %[[LOOP]] ]
; CHECK: [[LANES:%.*]] = trunc i128 [[LEFT]] to i64
; CHECK: [[MASK:%.*]] = call <vscale x 16 x i1> @llvm.get.active.lane.mask.nxv16i1.i64(i64 0, i64 [[LANES]])
; CHECK: call <vscale x 16 x i8> @llvm.masked.load.nxv16i8.p0({{.*}}<vscale x 16 x i1> [[MASK]],
; CHECK: call void @llvm.masked.store.nxv16i8.p0({{.*}}<vscale x 16 x i1> [[MASK]])
; CHECK: ret void
;
; ASM-LABEL: wide_length:
; ASM: whilelo
; ASM: ld1b
; ASM: st1b
; ASM: ret
  call void @llvm.memcpy.inline.p0.p0.i128(ptr %dst, ptr %src, i128 %len, i1 false)
  ret void
}

; Narrower lengths still use the scalable loop and are safely zero-extended.
define void @narrow_length(ptr %dst, ptr %src, i32 %len) {
; CHECK-LABEL: define void @narrow_length(
; CHECK: zext i32 %len to i64
; CHECK: call i64 @llvm.vscale.i64()
; CHECK: load <vscale x 16 x i8>, ptr
; CHECK: store <vscale x 16 x i8>
; CHECK: call <vscale x 16 x i8> @llvm.masked.load.nxv16i8.p0
; CHECK: call void @llvm.masked.store.nxv16i8.p0
; CHECK: ret void
  call void @llvm.memcpy.inline.p0.p0.i32(ptr %dst, ptr %src, i32 %len, i1 false)
  ret void
}
