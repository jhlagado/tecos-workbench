; The interpreter: everything that runs
; only while a program runs.

Part      EQU   1
%include "BIND.INC"
%include "LAYOUT.INC"
%include "RUNWORK.INC"
%include "RUNVARS.ASM"

  ORG RunOrg
; The stamp, the words for the file code
; and the jumps called by the core.
          DS    4
          DW    FileFCB
          DW    FileFCB+9
          DW    Record
  jp runCall     ; ioCall
  jp getMore     ; getRead
  jp INREDO      ; getLong
  jp brStop      ; getBreak
  jp runStart    ; partGo
  jp fileErr     ; ioError

%include "BZCON.ASM"
%include "FLOATS.ASM"
%include "NUMBERS.ASM"
%include "BZSTR.ASM"
%include "BZARRAY.ASM"
%include "WORDS.ASM"
%include "MATHS.ASM"
%include "BZEXEC.ASM"
%include "BZEXPR.ASM"
%include "BZINT.ASM"
%include "FRAMES.ASM"
%include "BZDATA.ASM"
%include "BZERROR.ASM"
%include "BZRST.ASM"
%include "SESSION.ASM"
%include "BZCHAN.ASM"
%include "BZMISC.ASM"
%include "BZFN.ASM"
%include "BZCALL.ASM"
%include "BZWATCH.ASM"
%include "SWAP.ASM"
RunEnd:

%IF PassNo
Exports:
  DB "RunLen EQU ",0
  DW RunEnd-RunOrg
  DB "%IF Part == 3",13,10
  DB "RUNLINE EQU ",0
  DW RUNLINE
  DB "NEXTLINE EQU ",0
  DW NEXTLINE
  DB "IFVALUE EQU ",0
  DW IFVALUE
  DB "SYNERR EQU ",0
  DW SYNERR
  DB "MORE EQU ",0
  DW MORE
  DB "PAST EQU ",0
  DW PAST
  DB "RT_CTX EQU ",0
  DW RT_CTX+RunEnd-RunWork
  DB "%ENDIF",13,10
  DB "%IF Part == 2",13,10
  DB "BRCOUNT EQU ",0
  DW BRCOUNT+RunEnd-RunWork
  DB "VARBASE EQU ",0
  DW VARBASE+RunEnd-RunWork
  DB "STRBASE EQU ",0
  DW STRBASE+RunEnd-RunWork
  DB "VAREND EQU ",0
  DW VAREND+RunEnd-RunWork
  DB "CELLLEN EQU ",0
  DW CELLLEN+RunEnd-RunWork
  DB "STRLEN EQU ",0
  DW STRLEN+RunEnd-RunWork
  DB "VSTK EQU ",0
  DW VSTK+RunEnd-RunWork
  DB "RT_CTX EQU ",0
  DW RT_CTX+RunEnd-RunWork
  DB "%ENDIF",13,10
  DW $-Exports
  DB $FF
%ELSE
  DB "END"       ; length check
%ENDIF
