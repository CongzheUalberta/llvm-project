; RUN: opt -passes=loop-fusion -loop-fusion-disable-cost-model -pass-remarks-missed=loop-fusion -disable-output < %s 2>&1 | FileCheck %s

; The first loop writes i16s at even offsets and the second at odd offsets.
; Fusion would reverse the two writes to byte 2, which get their values from
; opposite ends of the i16 even though both stores use the same constant.
; CHECK: [partial_overlap]{{.*}}Dependencies prevent fusion
define void @partial_overlap(ptr align 2 %out) {
entry:
  br label %first

first:
  %i = phi i64 [ 0, %entry ], [ %i.next, %first ]
  %p = getelementptr i16, ptr %out, i64 %i
  store i16 258, ptr %p, align 2
  %i.next = add nuw nsw i64 %i, 1
  %more = icmp ult i64 %i.next, 4
  br i1 %more, label %first, label %between

between:
  br label %second

second:
  %j = phi i64 [ 0, %between ], [ %j.next, %second ]
  %base = getelementptr i16, ptr %out, i64 %j
  %q = getelementptr i8, ptr %base, i64 1
  store i16 258, ptr %q, align 1
  %j.next = add nuw nsw i64 %j, 1
  %again = icmp ult i64 %j.next, 4
  br i1 %again, label %second, label %exit

exit:
  ret void
}
