; Read straight into the cleared image.
; Later parts overwrite record padding.

Image     EQU   $2000
Bdos      EQU   5

; Inline name, destination and length.
; Check END just past the measured part.

load:
  pop hl
  call name
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld (dest),de
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  push hl        ; next instruction
  ld hl,(dest)
  add hl,de
  ld (marker),hl
  inc hl
  inc hl
  inc hl
  ld (last),hl
  ld c,15        ; open
  call file
  inc a
  jr z,failed
  ld hl,(dest)
read:
  push hl
  call dma
  ld c,20        ; read sequential
  call file
  or a
  jr nz,failed
  pop hl
  ld de,128
  add hl,de
  ld de,(last)
  or a
  sbc hl,de
  add hl,de      ; restore address
  jr c,read      ; sum wrapped
  ld hl,(marker)
  ld a,(hl)
  cp 'E'
  jr nz,failed
  inc hl
  ld a,(hl)
  cp 'N'
  jr nz,failed
  inc hl
  ld a,(hl)
  cp 'D'
  jr nz,failed

  xor a
  ld (hl),a
  dec hl
  ld (hl),a
  dec hl
  ld (hl),a
  ld c,19        ; erase the BIN
  jp file

dest:     DW    0
marker:   DW    0
last:     DW    0
%include "DISK.INC"
