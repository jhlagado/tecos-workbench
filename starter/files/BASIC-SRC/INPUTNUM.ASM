%include "CLASSES.INC"
%include "CONSOLE.INC"
%include "STRINGS.INC"
%include "VAL.INC"
Origin    EQU   CB_IN+1*Shift
  ORG Origin
RT_PRINT  EQU   XPrint+2*Shift
RT_CTX    EQU   XRT_CTX+2*Shift
RT_BDS    EQU   XSafe+2*Shift
BCALL     EQU   XCall+2*Shift
BkKey     EQU   XKey+2*Shift
BkPoll    EQU   XPoll+2*Shift
BkCount   EQU   XCount+2*Shift
GORAIS    EQU   XGORAIS+3*Shift
ST_MAKE   EQU   CB_STR+SR_MAKE+4*Shift
ST_BYTE   EQU   CB_STR+SR_BYT+4*Shift
F32DEC    EQU   CB_DEC+DV_DEC+5*Shift

INNUMS    EQU   1
%include "INPUT.ASM"

ModEnd:
InFix:
  DW XLen,AT_LEN+1-Origin+$8000
  DW $3E00,AT_LEN+2-Origin
  DW $CD,AT_LEN-Origin
  DW XGet,AT_GET+1-Origin
  DW XExtra,AT_EXTRA+1-Origin
  DW XRedo,AT_REDO+1-Origin
  DW XMark,AT_LF+1-Origin
  DW XLine,AT_LINE+1-Origin
  DW XMark,AT_MARK+1-Origin
  DB ($-InFix)/4
Exports:
  DB "ZIN EQU ",0
  DW ModEnd-Origin
  DB "ZINFix EQU ",0
  DW Exports-InFix
  DB "IN_BEG EQU ",0
  DW IN_START-Origin
  DB "IN_ITM EQU ",0
  DW IN_ITEM-Origin
  DB "IN_FIN EQU ",0
  DW IN_END-Origin
  DB "IN_KEY EQU ",0
  DW IN_GET-Origin
  DW $-Exports
  DB $FE
