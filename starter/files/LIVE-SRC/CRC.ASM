crcBytes:

.byte:
  ld a,(de)
  inc de
  xor h
  ld b,a
  rrca
  rrca
  rrca
  rrca
  and 15
  xor b          ; x ^= x >> 4
  ld b,a
  rlca
  rlca
  rlca
  rlca
  and $F0
  xor l
  ld h,a
  ld a,b
  rlca
  rlca
  rlca
  rlca
  rlca
  ld l,a
  and 31
  xor h
  ld h,a
  ld a,l
  and $E0
  xor b
  ld l,a
  dec c
  jr nz,.byte
  ret
