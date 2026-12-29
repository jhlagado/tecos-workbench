%include "CLASSES.INC"
%include "CONSOLE.INC"
Origin    EQU   CB_DEC+1*Shift
  ORG Origin
DWORK     EQU   CB_DWORK+2*Shift
RT_CTX    EQU   XRT_CTX+3*Shift
GORAIS    EQU   XGORAIS+4*Shift

%include "DECWIDE.ASM"
%include "DECSTATE.ASM"
SrcNum    EQU   0    ; VAL and INPUT
%include "DECPARSE.ASM"
%include "DECF32.ASM"
; The error exits of the decimal parser
; that VAL and INPUT use at run time.
; The parser is the compiler's own,
; assembled into the library with these
; traps. The imports are the console
; context and the transfer module's
; error raise.

; A value too large for f32: OVERFLOW
; at the line in context word 0. The
; parser's checks for a state that
; cannot happen, TRAP_IQ, take the same
; exit. Never returns.

TRAP_FOV:
  ld hl,(RT_CTX)
  ld de,DVOVM    ; OVERFLOW
  ld b,DVOVN     ; its length
  jp GORAIS      ; never returns

DVOVM:    DB    "?OVERFLOW ERROR IN "
DVOVN     EQU   $-DVOVM
TRAP_IQ   EQU   TRAP_FOV

ModEnd:
Exports:
  DB "ZDV EQU ",0
  DW ModEnd-Origin
  DB "DV_DEC EQU ",0
  DW F32DEC-Origin
  DB "WDZ128 EQU ",0
  DW CB_WIDE+DZ128-Origin
  DB "WDC128 EQU ",0
  DW CB_WIDE+DC128-Origin
  DB "WDM128 EQU ",0
  DW CB_WIDE+DM128-Origin
  DB "WDMCOUNT EQU ",0
  DW CB_WIDE+DMCOUNT-Origin
  DB "WDL128 EQU ",0
  DW CB_WIDE+DL128-Origin
  DB "WDLSPAN EQU ",0
  DW CB_WIDE+DLSPAN-Origin
  DB "WDR128 EQU ",0
  DW CB_WIDE+DR128-Origin
  DB "WDRSPAN EQU ",0
  DW CB_WIDE+DRSPAN-Origin
  DB "WDG128 EQU ",0
  DW CB_WIDE+DG128-Origin
  DB "WDGSPAN EQU ",0
  DW CB_WIDE+DGSPAN-Origin
  DB "WDS128 EQU ",0
  DW CB_WIDE+DS128-Origin
  DB "WDSSPAN EQU ",0
  DW CB_WIDE+DSSPAN-Origin
  DB "WDB128 EQU ",0
  DW CB_WIDE+DB128-Origin
  DW $-Exports
  DB $FE
