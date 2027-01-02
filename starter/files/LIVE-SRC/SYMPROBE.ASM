  ld de,(PjCap)  ; At most every slot.
  ld (InTries),de
  jr .mask

.next:           ; The next slot.
  ld hl,(InTries)
  dec hl
  ld (InTries),hl
  ld a,h
  or l
  jr z,.full
  ld hl,(InSlot)
  inc hl

.mask:           ; Wrapped in the table.
  ld de,(PjCap)
  ld a,d
  cp 6
  jr nz,.binary

; Reduce the hash and wrap every
; subsequent probe at six pages.

  ld a,h

.mod:
  sub 6
  jr nc,.mod
  add a,6
  ld h,a
  jr .slot

.binary:
  dec de
  ld a,l
  and e
  ld l,a
  ld a,h
  and d
  ld h,a

.slot:
  ld (InSlot),hl
  call symAt
  ld a,(hl)
  or a
  jr z,.new
  ld de,(InName)
  ld b,8
  call cmpBytes
  jr nz,.next
  ld hl,(InSlot)
  ret

.full:

.new:
  scf
  ret
