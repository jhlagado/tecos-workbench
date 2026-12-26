CURFLIP:
  ld a,(VCOL)    ; no cursor cell while
                 ; a wrap is pending
  ld hl,VWID
  cp (hl)
  ret nc
  push bc
  ld hl,(VROW)   ; L = row, H = column
  ld b,l
  ld c,h
  push bc
  call VGET
  pop bc         ; position over VGET
  xor $80        ; toggle reverse bit
  call VPUT
  pop bc
  ret
