; CMDR's panel sort, included by
; cmdr.asm after dir.asm.

; Shell sort after merging extents.
; Slot is the end, Link the byte gap.
; Heads is free once hashing ends.

sortDir:
  rst panLd
  ret z
  ex de,hl
  call entAddr
  ld (Slot),hl
  ld hl,14
  ld (Link),hl
  call gapStart

.check:
  call inRange
  ret nc         ; already sorted
  call pair
  jr c,.sort
  ld de,14
  add hl,de
  jr .check

.sort:
  ld hl,gaps

.pass:
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  push hl
  ld (Link),de
  call gapStart

.outer:
  call inRange
  jr nc,.next
  push hl        ; next insertion

.inner:
  call pair
  jr nc,.done
  ld b,14        ; swap whole rows

.swap:
  ld c,(hl)
  ld a,(de)
  ld (hl),a
  ld a,c
  ld (de),a
  inc hl
  inc de
  djnz .swap
  ex de,hl
  ld de,-14
  add hl,de      ; earlier row
  ld de,(Heads)
  rst subDE
  add hl,de
  jr nc,.inner   ; another pair

.done:
  pop hl
  ld de,14
  add hl,de
  jr .outer

.next:
  pop hl
  ld a,(Link)
  cp 14          ; last gap is one
  jr nz,.pass
  ret

gaps:
  DW 301*14,132*14,57*14
  DW 23*14,10*14,4*14,14

gapStart:
  ld l,(ix+PTAB)
  ld h,(ix+PTAB+1)
  ld de,(Link)
  add hl,de
  ld (Heads),hl
  ret

inRange:
  ld de,(Slot)
  rst subDE
  add hl,de      ; CY below end
  ret

; CY if later HL precedes earlier DE.
; Names are unique after the scan.

pair:
  push hl
  ld de,(Link)
  rst subDE
  pop de
  push hl
  push de
  call same11
  pop hl
  pop de
  ret
