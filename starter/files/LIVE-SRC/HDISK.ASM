; One page above the normal build.
; The first page holds the addresses
; LVPACK needs from this assembly.

  DW PackEnd
  DW init,remove
  ALIGN 256
%INCLUDE "../src/disk.asm"

PackEnd:

; Reject an unsafe layout. The line
; above each error gives the test.
Used      EQU   PackEnd-Hdr+Xtra
Free      EQU   66-(Used+255)/256
Need      EQU   (Hdr-WkBase+255)/256
%IF WorkEnd-Hdr
  DS -1
%ENDIF
%IF (Free-Need)&$8000
  DS -1
%ENDIF
%IF ($6B00-BatchEnd)&$8000
  DS -1
%ENDIF
