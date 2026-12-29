; The first 57 bytes may be overwritten
; by the final interpreter record. Keep
; the 35 live bytes together above them.
; A backup may use the last 35 bytes.

NxPtr     EQU   RunWork+0
ForKind   EQU   RunWork+2
LastTag   EQU   RunWork+3
; The channel of the serial port and the
; one in use.
Serial    EQU   RunWork+4
NewChan   EQU   RunWork+5
Route     EQU   RunWork+6
OldCol    EQU   RunWork+7
FnTpl     EQU   RunWork+8
limitF    EQU   RunWork+10
RdKind    EQU   RunWork+14
DtPtr     EQU   RunWork+15
DtScan    EQU   RunWork+17
DtNextL   EQU   RunWork+19
DtCurN    EQU   RunWork+21
DtLNum    EQU   RunWork+23
; ON CHANGE: the first record.
Watches   EQU   RunWork+25
RdVal     EQU   RunWork+27
RdWord    EQU   RunWork+31
TgTop     EQU   RunWork+33
ClCell    EQU   RunWork+35
ClSrc     EQU   RunWork+37
ClaTab    EQU   RunWork+39
; NEXT and CALL never overlap.
FORWRD    EQU   ClaTab
FORCTMP   EQU   ClaTab+2
CLnAdr    EQU   RunWork+51
ClrOff    EQU   RunWork+52
; A list of ON CHANGE and the target in
; hand, which it compares together.
WGroup    EQU   RunWork+53
Rdadr     EQU   RunWork+55

; Set in pRun before loading.

RT_CTX    EQU   RunWork+57
BrCount   EQU   RunWork+81
Varend    EQU   RunWork+82
StrLen    EQU   RunWork+84
CellLen   EQU   RunWork+86
VarBase   EQU   RunWork+88
StrBase   EQU   RunWork+90

; Cleared when the backup is released.

KeyCount  EQU   RunWork+92
KeyBuf    EQU   RunWork+93
SavChar   EQU   RunWork+101
errTrap   EQU   RunWork+102
CtA       EQU   RunWork+104
CtBc      EQU   RunWork+105
CtDe      EQU   RunWork+107
CtHl      EQU   RunWork+109
Craf      EQU   RunWork+111
Crbc      EQU   RunWork+113
Crde      EQU   RunWork+115
Crhl      EQU   RunWork+117
LetSrc    EQU   RunWork+119
CurLine   EQU   RunWork+121
BodyAt    EQU   RunWork+123
ForCell   EQU   RunWork+125

; These are written before use.
VStk      EQU   RunIdle+0
VStkEnd   EQU   RunIdle+160
FWORK     EQU   RunIdle+160
; The work cells of the maths functions,
; clear of what F32BIN uses at FWORK.
MVBASE    EQU   FWORK+24
DWORK     EQU   FWORK
LOGWORK   EQU   FWORK
DNUM      EQU   DWORK
DDEN      EQU   DWORK+20
DPOWER    EQU   DWORK+40
DSIGN     EQU   DWORK+42
DFRACT    EQU   DWORK+43
DSIGS     EQU   DWORK+44
DTMP      EQU   DWORK+45
DQUOT     EQU   DWORK+45
DINPUT    EQU   DWORK+49
DRESULT   EQU   DWORK+51
DREM      EQU   DWORK+53
DOPT      EQU   DWORK+54
DSTEP     EQU   DWORK+55
