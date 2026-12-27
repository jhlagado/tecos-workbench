; Measure the resident workspace. BUILD
; assembles this first. MAKEROM reads
; the word at the end and writes it to
; WSBASE.ASM, so that no source holds
; the workspace's address.

WSBASE    EQU   $8000

%INCLUDE "../../src/layout.asm"
%INCLUDE "../../src/ram.asm"

; The workspace ends at the BIOS table.
; An ORG that goes backward here means
; that the bytes above the table have
; run into the ROM.

  ORG $C000
  DW RAMBIOS-(SHEND-WSBASE)
