%include "CLASSES.INC"
Origin    EQU   CB_CORE+1*Shift
  ORG Origin
FP_VAR    EQU   CB_WORK+2*Shift
TRAP_DIV  EQU   CB_DIV+3*Shift
TRAP_FOV  EQU   CB_OV+4*Shift

%include "FPUNPACK.ASM"
%include "FPPACK.ASM"
%include "FPADD.ASM"
%include "FPSUB.ASM"
%include "FPMUL.ASM"
%include "FPDIV.ASM"

ModEnd:
Exports:
  DB "ZAC EQU ",0
  DW ModEnd-Origin
  DB "XAdd EQU ",0
  DW FADD
  DB "XSub EQU ",0
  DW FSUB
  DB "XMul EQU ",0
  DW FMUL
  DB "XDiv EQU ",0
  DW FDIV
  DW $-Exports
  DB $FE
