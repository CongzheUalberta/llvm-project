; RUN: opt -mtriple=aarch64 -mattr=+sve -passes=pre-isel-intrinsic-lowering -S %s | FileCheck %s --check-prefix=IR --implicit-check-not=vscale --implicit-check-not=llvm.masked
; RUN: llc -mtriple=aarch64 -mattr=+sve %s -o - | FileCheck %s --check-prefix=ASM --implicit-check-not=rdvl --implicit-check-not='{{[pz][0-9]+[., /]}}'

; Scalable-vector support does not override noimplicitfloat, including for
; integer memory operations.
define void @no_vector_registers(ptr %dst, ptr %src, i64 %len) noimplicitfloat {
; IR-LABEL: define void @no_vector_registers(
; IR: [[VALUE:%.*]] = load i8, ptr {{.*}}, align 1
; IR: store i8 [[VALUE]], ptr {{.*}}, align 1
; IR: ret void
;
; ASM-LABEL: no_vector_registers:
; ASM: ldrb w[[VALUE:[0-9]+]],
; ASM: strb w[[VALUE]],
; ASM: ret
  call void @llvm.memcpy.inline.p0.p0.i64(ptr %dst, ptr %src, i64 %len, i1 false)
  ret void
}
