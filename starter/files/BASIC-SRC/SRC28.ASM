; Flip VR's sign when MSIGN is 80h, and
; leave it when MSIGN is 0. A zero VR
; stays positive.

MFSIGNR:
  ld a,VR        ; the result
  call MFTST
  or a           ; zero?
  ret z          ; stays positive
  ld a,(MSIGN)
  ld hl,MVBASE+4*VR+3
  xor (hl)       ; flip the sign bit
  ld (hl),a
  ret
