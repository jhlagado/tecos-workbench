; The editor: everything that runs only
; while no program does.

Part      EQU   2
%include "BIND.INC"
%include "LAYOUT.INC"
%include "DEFAULT.INC"
%include "VARS.INC"

  ORG EditOrg
; The stamp, the words for the file code
; and the jumps called by the core.
          DS    4
          DW    FileFCB
          DW    FileFCB+9
          DW    Record
  jp 5           ; ioCall
  jp edKey       ; getRead
  jp pLong       ; getLong
  jp edShow      ; getBreak
  jp edBack      ; partGo
  jp edIoErr     ; ioError
  jp edNoRun     ; noRun

%include "EDITKEYS.ASM"
%include "RETURN.ASM"
%include "WDEC.ASM"
%include "DOCS.ASM"
%include "BZTOKEN.ASM"
%include "BZKTAB.ASM"
%include "EDLEX.ASM"
KeyEdit   EQU   1
%include "KEYWORDS.INC"
%include "COMPILE.ASM"
%include "CODEC.ASM"
%include "SPELL.ASM"
%include "RESOLVE.ASM"
%include "SCREEN.ASM"
%include "ROWS.ASM"
%include "STORAGE.ASM"
%include "IMPORT.ASM"
%include "ACTIONS.ASM"
%include "KEYS.ASM"

%IF PassNo
Exports:
  DB "SwapLen EQU ",0
  DW Exports-EditOrg
  DB "%IF Part == 3",13,10
  DB "PNOMEM EQU ",0
  DW PNOMEM
  DB "LKHEADER EQU ",0
  DW LKHEADER
  DB "PKRAW EQU ",0
  DW PKRAW
  DB "PKBOUND EQU ",0
  DW PKBOUND
  DB "PCMPPAIR EQU ",0
  DW PCMPPAIR
  DB "PDIFFBC EQU ",0
  DW PDIFFBC
  DB "EDWIPE EQU ",0
  DW EDWIPE
  DB "EDMSG EQU ",0
  DW EDMSG
  DB "PFRESH EQU ",0
  DW PFRESH
  DB "PKINIT EQU ",0
  DW PKINIT
  DB "EDRESET EQU ",0
  DW EDRESET
  DB "EDSHOW EQU ",0
  DW EDSHOW
  DB "BASTYPE EQU ",0
  DW BASTYPE
  DB "EDLOAD EQU ",0
  DW EDLOAD
  DB "BCHASH EQU ",0
  DW BCHASH
  DB "EDREPLY EQU ",0
  DW EDREPLY
  DB "EDERROR EQU ",0
  DW EDERROR
  DB "PNEXTROW EQU ",0
  DW PNEXTROW
  DB "PNAMED EQU ",0
  DW PNAMED
  DB "%ENDIF",13,10
  DW $-Exports
  DB $FF
%ELSE
  DB "END"       ; length check
%ENDIF
