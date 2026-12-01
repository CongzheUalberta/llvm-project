; RUN: opt -mtriple=aarch64 -mattr=+sve -passes=pre-isel-intrinsic-lowering -S %s | FileCheck %s

; At vscale = 1, a length of 17 reaches the masked tail at base + 16.
; Neither the loop nor the tail can retain the original stronger alignment.
define void @overaligned(ptr %dst, ptr %src, i64 %len) {
; CHECK-LABEL: define void @overaligned(
; CHECK: load <vscale x 16 x i8>, ptr {{.*}}, align 16
; CHECK-NEXT: store <vscale x 16 x i8> {{.*}}, ptr {{.*}}, align 16
; CHECK: call <vscale x 16 x i8> @llvm.masked.load.nxv16i8.p0(ptr align 16
; CHECK-NEXT: call void @llvm.masked.store.nxv16i8.p0({{.*}}, ptr align 16
  call void @llvm.memcpy.inline.p0.p0.i64(ptr align 32 %dst, ptr align 64 %src, i64 %len, i1 false)
  ret void
}

; Alignments below the minimum stride remain valid on both pointers.
define void @underaligned(ptr %dst, ptr %src, i64 %len) {
; CHECK-LABEL: define void @underaligned(
; CHECK: load <vscale x 16 x i8>, ptr {{.*}}, align 8
; CHECK-NEXT: store <vscale x 16 x i8> {{.*}}, ptr {{.*}}, align 4
; CHECK: call <vscale x 16 x i8> @llvm.masked.load.nxv16i8.p0(ptr align 8
; CHECK-NEXT: call void @llvm.masked.store.nxv16i8.p0({{.*}}, ptr align 4
  call void @llvm.memcpy.inline.p0.p0.i64(ptr align 4 %dst, ptr align 8 %src, i64 %len, i1 false)
  ret void
}
