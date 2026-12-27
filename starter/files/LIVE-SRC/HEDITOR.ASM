; One page above the normal build.
; The first page holds the addresses
; LVPACK needs from this assembly.

  DW PackEnd
  DW init,remove
  DW EdEnd,checks,records
  DW ov1,ov1X,ov1I,ov1R
  DW ov2,ov2X,ov2I,ov2R
  DW ov3,ov3X,ov3I,ov3R
  DW ov4,ov4X,ov4I,ov4R
  ALIGN 256
%INCLUDE "../src/editor.asm"

PackEnd:

; Reject an unsafe layout. The line
; above each error gives the test.
%IF Hdr-Session-38*256
  DS -1
%ENDIF
%IF (OutBuf&255) == 255
  DS -1
%ENDIF
%IF FtKeep-FtLen-1
  DS -1
%ENDIF
%IF ov3E-FtKeep
  DS -1
%ENDIF
%IF (FtLim-FtKeep-1)&$8000
  DS -1
%ENDIF
%IF (ov3+13*256-FtLim-9)&$8000
  DS -1
%ENDIF
