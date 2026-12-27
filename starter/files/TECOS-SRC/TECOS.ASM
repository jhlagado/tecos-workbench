; The whole ROM, for BUILD on the card.
; ROM.ASM starts at the workspace below
; the ROM. MAKEROM finds the ROM's own
; bytes from the count and FFh after it.

%INCLUDE "../../src/rom.asm"

  DW $-$C000
  DB $FF
