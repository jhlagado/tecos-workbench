  DS ov3+13*256-$

ov4:
  DB 'D',4,0,1
  DW 0,0,0,0
  DB 0,0,0
  DW 0
%IF Tbug
  DB "TBUG_OV4"
%ELSE
  DB "LIVE_OV4"
%ENDIF

ov4I:
  ld hl,0

ov4R:
  xor a
  ret
  DS 2

ov4B:
%INCLUDE "e4rows.asm"
%INCLUDE "e4clip.asm"
%IF Tbug
%INCLUDE "clrpts.asm"
%INCLUDE "vwload.asm"
%INCLUDE "edview.asm"
%ENDIF

ov4E:
  DS 31-((ov4E-ov4B+7)&31)
  DB "LIVE",1,4
  DW ov4E-ov4B

ov4X:
