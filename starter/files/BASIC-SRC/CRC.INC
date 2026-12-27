; CRC-32, reflected, over BC bytes
; from HL. Return the four bytes in
; Sign, low first. No lookup table.

crc:
  ld de,$FFFF
  ld (Sign),de
  ld (Sign+2),de
crcByte:
  ld a,(Sign)
  xor (hl)
  ld (Sign),a
  inc hl
  push hl
  push bc
  ld b,8
crcBit:
  ld hl,Sign+3
  srl (hl)
  dec hl
  rr (hl)
  dec hl
  rr (hl)
  dec hl
  rr (hl)
  jr nc,crcNext
  ld a,(hl)
  xor $20
  ld (hl),a
  inc hl
  ld a,(hl)
  xor $83
  ld (hl),a
  inc hl
  ld a,(hl)
  xor $B8
  ld (hl),a
  inc hl
  ld a,(hl)
  xor $ED
  ld (hl),a
crcNext:
  djnz crcBit
  pop bc
  pop hl
  dec bc
  ld a,b
  or c
  jr nz,crcByte
  ld hl,Sign
  ld b,4
crcEnd:
  ld a,(hl)
  cpl
  ld (hl),a
  inc hl
  djnz crcEnd
  ret

Sign:     DS    4
