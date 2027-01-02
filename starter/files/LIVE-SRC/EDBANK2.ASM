  DS ov1+13*256-$

ov2:
  DB 'D',4,0,1
  DW 0,0,0,0
  DB 0,0,0
  DW 0
%IF Tbug
  DB "TBUG_OV2"
%ELSE
  DB "LIVE_OV2"
%ENDIF

ov2I:
  ld hl,0

ov2R:
  xor a
  ret
  DS 2

ov2B:
%INCLUDE "e2proj.asm"
%INCLUDE "e2files.asm"
%IF Tbug
%INCLUDE "ckmark.asm"
%INCLUDE "wrnew.asm"

; Tab or Backspace while completing.

cpKey:
  ld a,b
  cp 9
  jp nz,cpUndo
%INCLUDE "e3clip.asm"
%ENDIF

ov2E:
  DS 31-((ov2E-ov2B+7)&31)
  DB "LIVE",1,2
  DW ov2E-ov2B

ov2X:
