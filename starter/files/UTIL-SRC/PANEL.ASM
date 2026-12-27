; The status rows are 20 cells wide.
; Clear the GLCD's extra column and
; lower rows before drawing them.
; Leave the serial channel untouched.

panelCls:
  ld a,(Panel)
  cp HWBGLCD
  ret nz
  ld de,Clear
  ld c,9         ; home and erase
  jp BDOS

Clear:    DB    27,"[H",27,"[2J$"
