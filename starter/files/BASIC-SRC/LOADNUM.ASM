%include "CLASSES.INC"
Origin    EQU   CB_LOAD
  ORG Origin
TRAP_IQ   EQU   CB_QTY+1*Shift

%include "F32LOAD.ASM"

ModEnd:
Exports:
  DB "ZAL EQU ",0
  DW ModEnd-Origin
  DB "XLoad EQU ",0
  DW F32LOAD
  DB "XCan EQU ",0
  DW F32CAN
  DW $-Exports
  DB $FE
