; RUN: opt -passes=memcpyopt -inline-memcpy-threshold=128 -verify-memoryssa -S %s | FileCheck %s --check-prefixes=I7,AT128,INLINE
; RUN: opt -passes=memcpyopt -inline-memcpy-threshold=255 -verify-memoryssa -S %s | FileCheck %s --check-prefixes=I7,AT255,INLINE

; Every i7 length fits under either threshold.
define void @copy_i7(ptr %dst, ptr %src, i7 %len) {
; I7-LABEL: define void @copy_i7(
; I7-NEXT:    call void @llvm.memcpy.inline.p0.p0.i7(ptr %dst, ptr %src, i7 %len, i1 false)
; I7-NEXT:    ret void
  call void @llvm.memcpy.p0.p0.i7(ptr %dst, ptr %src, i7 %len, i1 false)
  ret void
}

; 128 fits in an unsigned i8 and is printed as -128 in IR. At 255, even
; the largest i8 length qualifies for unconditional inlining.
define void @copy_i8(ptr %dst, ptr %src, i8 %len) {
; AT128-LABEL: define void @copy_i8(
; AT128-NEXT:    [[CMP:%.*]] = icmp ule i8 %len, -128
; AT128-NEXT:    br i1 [[CMP]], label %call.memcpy.inline, label %call.memcpy.original
; AT128:       call.memcpy.original:
; AT128-NEXT:    call void @llvm.memcpy.p0.p0.i8(ptr %dst, ptr %src, i8 %len, i1 false)
; AT128:       call.memcpy.inline:
; AT128-NEXT:    call void @llvm.memcpy.inline.p0.p0.i8(ptr %dst, ptr %src, i8 %len, i1 false)
; AT255-LABEL: define void @copy_i8(
; AT255-NEXT:    call void @llvm.memcpy.inline.p0.p0.i8(ptr %dst, ptr %src, i8 %len, i1 false)
; AT255-NEXT:    ret void
  call void @llvm.memcpy.p0.p0.i8(ptr %dst, ptr %src, i8 %len, i1 false)
  ret void
}

define void @already_inline(ptr %dst, ptr %src, i8 %len) {
; INLINE-LABEL: define void @already_inline(
; INLINE-NEXT:    call void @llvm.memcpy.inline.p0.p0.i8(ptr %dst, ptr %src, i8 %len, i1 false)
; INLINE-NEXT:    ret void
  call void @llvm.memcpy.inline.p0.p0.i8(ptr %dst, ptr %src, i8 %len, i1 false)
  ret void
}
