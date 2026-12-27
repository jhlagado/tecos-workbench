%include "CLASSES.INC"
%include "LOADNUM.INC"
%include "ARITH.INC"
Origin    EQU   CB_BIN
  ORG Origin
F32LOAD   EQU   XLoad+1*Shift
F32CAN    EQU   XCan+1*Shift
FADD      EQU   XADD+2*Shift
FSUB      EQU   XSUB+2*Shift
FMUL      EQU   XMUL+2*Shift
FDIV      EQU   XDIV+2*Shift
TRAP_IQ   EQU   CB_QTY+3*Shift

%include "F32OPER.ASM"

ModEnd:
Exports:
  DB "ZAB EQU ",0
  DW ModEnd-Origin
  DB "XBin EQU ",0
  DW F32BIN
  DW $-Exports
  DB $FE
