; RUN: opt -mtriple=aarch64 -mattr=+sve -passes=pre-isel-intrinsic-lowering -S %s | FileCheck %s

; Wider lengths must not be zero-extended or truncated to i64. Retain the
; original length type through the generic lowering.
define void @wide_length(ptr %dst, ptr %src, i128 %len) {
; CHECK-LABEL: define void @wide_length(
; CHECK: icmp ne i128 %len, 0
; CHECK: [[INDEX:%.*]] = phi i128
; CHECK: [[VALUE:%.*]] = load i8, ptr {{.*}}, align 1
; CHECK: store i8 [[VALUE]], ptr {{.*}}, align 1
; CHECK: [[NEXT:%.*]] = add i128 [[INDEX]], 1
; CHECK-NEXT: {{%.*}} = icmp ult i128 [[NEXT]], %len
; CHECK: ret void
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
