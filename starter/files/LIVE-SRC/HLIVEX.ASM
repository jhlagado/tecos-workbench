; One page above the normal build.
; The first page holds the addresses
; LVPACK needs from this assembly.

  DW PackEnd
  ALIGN 256
%INCLUDE "../src/livex.asm"

PackEnd:

; Reject an unsafe layout. The line
; above each error gives the test.
; The high copy is one page up.
%IF Hdr-$0300
  DS -1
%ENDIF
%IF (TblBase-WorkEnd)&$8000
  DS -1
%ENDIF
