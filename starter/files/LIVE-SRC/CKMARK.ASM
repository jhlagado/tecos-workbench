ckMark:
  ld a,(WkLine)
  and 127
  ret nz
  ld hl,CkN
  ld a,(hl)
  inc (hl)
  call ckByte
  ex de,hl
  ld hl,WkLine
  ld bc,CKSZ
  ldir
  ret
