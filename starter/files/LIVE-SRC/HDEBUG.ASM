; One page above the normal build.
; The first page holds the addresses
; LVPACK needs from this assembly.

  DW PackEnd
  DW init,remove
  ALIGN 256
%INCLUDE "../src/debug.asm"

PackEnd:

; Reject an unsafe layout. The line
; above each error gives the test.
Pages     EQU   (PackEnd-Hdr+255)/256
Room      EQU   (66-Pages)*256
%IF Hdr-ProjBase-ProjSize
  DS -1
%ENDIF
%IF (Room-ProjSize)&$8000
  DS -1
%ENDIF
%IF Hdr-StopEnd-Room
  DS -1
%ENDIF
%IF Session-StopEnd+512
  DS -1
%ENDIF
%IF Hits-Choice-2
  DS -1
%ENDIF
%IF Pending-Choice-3
  DS -1
%ENDIF
%IF SkipN-Choice-4
  DS -1
%ENDIF
%IF SvcArena-Sargs
  DS -1
%ENDIF
%IF Sargs-Session-289
  DS -1
%ENDIF
%IF EditView-Sargs-164
  DS -1
%ENDIF
%IF Pick-EditView-5
  DS -1
%ENDIF
%IF (StopEnd-Pick-1)&$8000
  DS -1
%ENDIF
%IF GuestLcd-StartIO
  DS -1
%ENDIF
%IF GuestAt-GuestLcd-80
  DS -1
%ENDIF
%IF CdLine-GuestAt-1
  DS -1
%ENDIF
%IF (Offer-RunEnd)&$8000
  DS -1
%ENDIF
%IF Hsn-RawCom
  DS -1
%ENDIF
%IF (IoBegin-HsEnd)&$8000
  DS -1
%ENDIF
%IF (255-HsEnd+Hsn)&$8000
  DS -1
%ENDIF
%IF CheckRun-ErrMode-1
  DS -1
%ENDIF
%IF TdbStk-CheckRun-96
  DS -1
%ENDIF
%IF (CheckRun-LiveInit-1)&$8000
  DS -1
%ENDIF
%IF TdbStk-VarEnd
  DS -1
%ENDIF
%IF Hdr-NameFcb-ArTop
  DS -1
%ENDIF
%IF (Hdr-MapEnd-ArTop)&$8000
  DS -1
%ENDIF
; Unsigned distances below the header.
MBelow    EQU   (Hdr-MapEnd)&$FFFF
SBelow    EQU   (Hdr-SymBuf)&$FFFF
%IF (SBelow-MBelow-130)>>16&1
  DS -1
%ENDIF
%IF Vals-StopEnd
  DS -1
%ENDIF
%IF (MapWork-Vals-4096)&$8000
  DS -1
%ENDIF
