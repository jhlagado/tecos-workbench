; BUILD adds a length and a marker for
; MAKEROM to find in the last record.
; Assemble TECOS.ASM for raw output.

%INCLUDE "tecos.asm"

  DW $-$C000
  DB $FF
