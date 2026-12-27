; One page above the normal build.
; The first page holds the addresses
; LVPACK needs from this assembly.

  DW PackEnd
  DW init,remove
  ALIGN 256
%INCLUDE "../src/live.asm"

PackEnd:

; Reject an unsafe layout. The line
; above each error gives the test.
%IF Hdr-LiveBase-68*256
  DS -1
%ENDIF
%IF LiveEnd-LiveBase-256
  DS -1
%ENDIF
