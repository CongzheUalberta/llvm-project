; RUN: opt -passes=loop-fusion -loop-fusion-disable-cost-model -pass-remarks-missed=loop-fusion -disable-output < %s 2>&1 | FileCheck %s

; The second loop writes 2 only on its first iteration. After fusion, a
; later iteration of the first loop would overwrite it with 1.
; CHECK: [conditional_store]{{.*}}Dependencies prevent fusion
define void @conditional_store(ptr %out) {
entry:
  br label %first

first:
  %i = phi i64 [ 0, %entry ], [ %i.next, %first ]
  store i8 1, ptr %out
  %i.next = add nuw nsw i64 %i, 1
  %more = icmp ult i64 %i.next, 4
  br i1 %more, label %first, label %between

between:
  br label %second

second:
  %j = phi i64 [ 0, %between ], [ %j.next, %latch ]
  %first.iter = icmp eq i64 %j, 0
  br i1 %first.iter, label %write, label %latch

write:
  store i8 2, ptr %out
  br label %latch

latch:
  %j.next = add nuw nsw i64 %j, 1
  %again = icmp ult i64 %j.next, 4
  br i1 %again, label %second, label %exit

exit:
  ret void
}
