; The f32 load, unary and binary entries
; and the core below them.

FP_VAR    EQU   FWORK
TRAP_IQ   EQU   QHOOK
TRAP_DIV  EQU   DHOOK
TRAP_FOV  EQU   OHOOK

%include "F32LOAD.ASM"
%include "F32UNA.ASM"
%include "FPUNPACK.ASM"
%include "FPPACK.ASM"
%include "FPADD.ASM"
%include "FPSUB.ASM"
%include "FPMUL.ASM"
%include "FPDIV.ASM"
%include "F32OPER.ASM"

MFBINARY  EQU   F32BIN
