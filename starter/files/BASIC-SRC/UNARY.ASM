%include "CLASSES.INC"
%include "LOADNUM.INC"
Origin    EQU   CB_UNA
  ORG Origin
F32LOAD   EQU   XLoad+1*Shift
F32CAN    EQU   XCan+1*Shift
TRAP_IQ   EQU   CB_QTY+2*Shift

%include "F32UNA.ASM"

ModEnd:
Exports:
  DB "ZAU EQU ",0
  DW ModEnd-Origin
  DW $-Exports
  DB $FE
