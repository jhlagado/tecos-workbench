; The five probes run in load order.
; Parts not yet measured need only a
; provisional value for sizing code.
; Pass zero binds all measured values.

%IF PassNo == 1
RunOrg    EQU   $100
%ELSE
%include "PCORE.INC"
%ENDIF
%IF PassNo == 0
%include "PRUN.INC"
%include "PEDIT.INC"
%include "PBOOT.INC"
%include "PLINK.INC"
%ELSE
; The final probe sees the exact editor
; layout before it exports entry points.
%IF PassNo == 5
LinkLen   EQU   0
%include "PRUN.INC"
%include "PEDIT.INC"
%include "PBOOT.INC"
%ELSE
%IF PassNo == 3
%include "PRUN.INC"
%ELSE
%IF PassNo == 4
%include "PRUN.INC"
%ELSE
RunLen    EQU   0
%ENDIF
%ENDIF
%IF PassNo == 4
%include "PEDIT.INC"
%ELSE
SwapLen   EQU   0
%ENDIF
BootLen   EQU   0
LinkLen   EQU   0
LkBase   EQU   0
LkFirst  EQU   0
LkMode   EQU   0
LkPack   EQU   0
LkBuild  EQU   0
%ENDIF
%ENDIF

EditOrg   EQU   RunOrg
RunWork   EQU   RunOrg+RunLen
; The last whole record may overwrite
; the cold fields below RunVars.
RunVars   EQU   RunWork+57
SaveMin   EQU   RunVars+35
VarsLen   EQU   127
RunIdle   EQU   RunWork+VarsLen+128
EditWork  EQU   EditOrg+SwapLen
RunFoot   EQU   RunIdle+233+36+52+768
KeepAt    EQU   RunFoot
KeepTop   EQU   KeepAt+RunLen

; Four stamp bytes, three words, then
; the common table of absolute jumps.

FcbAt     EQU   RunOrg+4
ExtAt     EQU   FcbAt+2
RecAt     EQU   ExtAt+2
ioCall    EQU   RecAt+2
getRead   EQU   ioCall+3
getLong   EQU   getRead+3
getBreak  EQU   getLong+3
partGo    EQU   getBreak+3
ioError   EQU   partGo+3
noRun     EQU   ioError+3

; Sector starts, whole record reads.

RunRec    EQU   ((RunOrg-256+511)>>9)*4
RunCnt    EQU   (RunLen+127)>>7
EditRec   EQU   RunRec+((RunCnt+3)&$FC)
EditCnt   EQU   (SwapLen+127)>>7
EditMem   EQU   256+EditRec*128
EditLen   EQU   SwapLen+BootLen
RunMem    EQU   256+RunRec*128
RestLen   EQU   RunLen-SwapLen

; Link starts at the next sector after
; the editor and its cold start.
LinkRec   EQU   EditRec+(((EditLen+511)>>9)*4)
LinkFile  EQU   LinkRec*128
LinkCnt   EQU   (LinkLen+127)>>7
FlowRec   EQU   LinkRec+4
FlowFile  EQU   FlowRec*128
FlowLen   EQU   768
StageLen  EQU   LinkFile+LinkLen+256-EditMem
