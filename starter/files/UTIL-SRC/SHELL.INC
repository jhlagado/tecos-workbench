; The ROM's handoff to SHELL.COM, shared
; by src/ram.asm's ShBlk and the shell.
; Fixed addresses, checked by
; tools/build.mjs against the ROM.
; docs/shell-interface.md explains it.
; The bytes last over warm boots and
; cold boot clears them.

SH_STATE  EQU   $BE4C
SH_EVENT  EQU   SH_STATE+1
SH_ORG    EQU   SH_STATE+2
SH_HIST   EQU   SH_STATE+3
SH_COUNT  EQU   SH_STATE+4
SH_SYS    EQU   SH_STATE+5
SH_NEXT   EQU   SH_STATE+6
SH_RUN    EQU   SH_STATE+8
SH_STUB   EQU   SH_STATE+10
SH_SFCB   EQU   SH_STATE+12
SH_SOFF   EQU   SH_STATE+48
SH_SOPEN  EQU   SH_STATE+49
SH_BUF    EQU   SH_STATE+50
SH_LEN    EQU   SH_STATE+51
SH_LINE   EQU   SH_STATE+52

; SH_STATE's bits. The shell clears
; SHB_SEL to leave. SHB_FRSH skips the
; ROM's next new row. The last two are
; the shell's own.

SHB_SEL   EQU   0
SHB_FRSH  EQU   4
SHB_COND  EQU   5
SHB_EXIT  EQU   6

; SH_EVENT's bits: why the shell runs.
; The ROM sets all but SHE_RUN, which
; the shell sets to have the piece at
; SH_RUN started as it returns.

SHE_LINE  EQU   0
SHE_DROP  EQU   1
SHE_NONE  EQU   2
SHE_BOOT  EQU   3
SHE_RUN   EQU   4
SHE_BAD   EQU   5
SHE_MON3  EQU   6

; Other resident bytes the shell uses:
; the loaded file's end, the lowest
; service's page and the pager's row and
; column.

SH_TOP    EQU   $BF56
SH_SVC    EQU   $BF5E
SH_PAGE   EQU   $BF64

; The cells shown since the console was
; cleared, src/ram.asm's SHVIS, and the
; console's columns, 0 on serial.

SH_VIS    EQU   $BF61
SH_WID    EQU   $BFEA
