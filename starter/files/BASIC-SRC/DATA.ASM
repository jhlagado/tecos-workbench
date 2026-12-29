; BASC's constant data. BASEC.ASM
; includes this file last, so CodeEnd
; ends the code and the constants below
; follow it in BASC.COM. The workspace's
; layout is in WORK.ASM, ahead of the
; code. The 256-byte stack follows the
; workspace, and COMEND, its top, is the
; end of everything the compiler
; occupies.

CodeEnd:

; File types and names, in FCB form
; with no drive byte. BAS is the default
; source type and COM the output's.
; makeTemp steps TempName's six digits
; until the name is free. Magic begins
; every generated program's footer.

BasType:  DB    "BAS"
ComType:  DB    "COM"
TempName: DB    "BZ000000$$$"
Magic:    DB    "BZ01"

; The RST image: a JP for each of RST 1
; to RST 5, at 0008h to 0028h, to emit,
; wordOut, emits, spaces and ldHlw. RST
; 6 is left to the debugger, so emitW
; is a CALL. rstSwap exchanges the five
; with the vectors, so while the
; compiler runs this image holds the
; old ones, and finish swaps them back.

RstImg:   DB    $C3
          DW    emit
          DB    $C3
          DW    rgOp
          DB    $C3
          DW    emits
          DB    $C3
          DW    spaces
          DB    $C3
          DW    emitW

; Each "$" message is printed by BDOS
; function 9. MEMLEN is
; the TPA message without its "$", the
; record TED.ERR receives.

OkMsg:    DB    "COM written",13,10,"$"
UseMsg:   DB    "Usage: BASC [d:]name",13,10,"$"
MemMsg:   DB    "TPA too small",13,10,"$"
MEMLEN    EQU   $-MemMsg-1

; The backup's type while an old COM is
; replaced, and CP/M's default FCB and
; record buffer, which the TED.ERR
; code uses.

BakType:  DB    "$$B"
DEFFCB    EQU   $5C
DEFDMA    EQU   $80

; The compiler's own failures and the
; warnings for a close that fails.

ExistMsg: DB    "Output is read-only",13,10,"$"
IoMsg:    DB    "File I/O failed",13,10,"$"
ChngMsg:  DB    "Source changed",13,10,"$"
CapMsg:   DB    "Capacity exceeded",13,10,"$"
BadMsg:   DB    "Invalid source byte",13,10,"$"
OrdMsg:   DB    "Line numbers must"
          DB    " ascend",13,10,"$"
DupMsg:   DB    "Duplicate line",13,10,"$"
LineMsg:  DB    "Bad line number",13,10,"$"
TempMsg:  DB    "Temporary retained: $"
FinWarn:  DB    "Final$"
SrcWarn:  DB    "Source$"
OutWarn:  DB    "Temporary$"
CloseF:   DB    " close failed"
          DB    13,10,"$"
EndMsg:   DB    13,10,"$"

; ErpTail follows the line number in a
; TED.ERR record: column 1, then the
; message. Tedses and TedErr are
; TED's session and error files, as a
; drive byte and an 8.3 name.

; ModTab lists the optional runtime
; modules and work areas, in the order
; they follow the application. mlRun
; lays them out and mpRun emits them.
; A record is:
;   DW the MOD byte that selects it
;   DB a mask: it is selected when that
;      byte AND the mask is not zero
;   DW the NOUT word that gets its
;      address in the program
;   DW its BASC.RTL directory entry, or
;      8000h plus the size of a work
;      area, which is zeroed instead
;   DB the count of its classes, then
;      each class's MclTab number, in
;      the order its fixups use them
; A zero word ends the table.
; MODMATH's bits are 1 the binary core,
; 2 unary, 4 the slot arena, 8 floor,
; 16 compare, 32 logic, 64 the 16-bit
; conversions and 128 FOR.

ModTab:
  DW MODMATH     ; the loader, for any
  DB $FF         ; maths at all
  DW NOUTLOAD,RL_AL
  DB 1,1         ; quantity hook
  DW MODMATH     ; unary operators
  DB 2
  DW NOUTUNA,RL_AU
  DB 2,0,1       ; loader, quantity
  DW MODMATH     ; the arithmetic core
  DB 1
  DW NOUTCORE,RL_AC

; Itself, its work area and the
; division and overflow hooks.

  DB 4,2,3,4,5
  DW MODMATH     ; binary operators
  DB 1
  DW NOUTBIN,RL_AB
  DB 3,0,2,1     ; loader, core, hook
  DW MODMATH     ; the core's 24-byte
  DB 1           ; work area
  DW NOUTMW,24+$8000
  DB 0
  DW MODMATH     ; floor
  DB 8
  DW NOUTFLO,RL_IF
  DB 2,6,1       ; itself, quantity
  DW MODMATH     ; comparison
  DB 16
  DW NOUTCMP,RL_CM
  DB 3,7,0,1     ; itself, loader, hook
  DW MODMATH     ; 16-bit conversions,
  DB 96          ; for logic as well
  DW NOUTI16,RL_I6
  DB 4,8,6,1,12  ; and the console
  DW MODMATH     ; logic
  DB 32
  DW NOUTLOG,RL_LG

; Itself, conversions, its work area
; and the quantity hook.

  DB 4,9,8,10,1
  DW MODMATH     ; logic's 4-byte
  DB 32          ; work area
  DW NOUTLW,4+$8000
  DB 0
  DW MODMATH     ; FOR and NEXT
  DB 128
  DW NOUTFOR,RL_FR

; Itself, console, transfer, control,
; binary, compare and conversions.

  DB 7,11,12,13,14,15,7,8
  DW MODARR      ; arrays: console,
  DB $FF         ; transfer, conversions
  DW NOUTARR,RL_AR
  DB 4,16,12,13,8
  DW MODSTR      ; strings
  DB $FF
  DW NOUTSTR,RL_SR
  DB 3,17,12,13  ; console, transfer
  DW MODVAL      ; the decimal parser
  DB $FF         ; and its work area
  DW NOUTVAL,RL_DV
  DB 4,18,19,12,13
  DW MODVAL      ; the parser's 400
  DB $FF         ; bytes of work area
  DW NOUTDVW,400+$8000
  DB 0
  DW MODDATA     ; READ and DATA
  DB $FF
  DW NOUTDT,RL_DT
  DB 3,20,12,13
  DW MODIN       ; numeric INPUT
  DB 1
  DW NOUTIN,RL_IN

; Itself, console, transfer, strings
; and the decimal parser.

  DB 5,21,12,13,17,18
  DW MODIN       ; string INPUT and GET
  DB 2
  DW NOUTIN,RL_IS
  DB 4,21,12,13,17
  DW MODFN       ; DEF FN calls
  DB $FF
  DW NOUTFN,RL_FN
  DB 3,22,12,13
  DW MODMF       ; maths functions
  DB $FF
  DW NOUTMF,RL_MF

; Itself, console, transfer, binary,
; floor and conversions.

  DB 6,23,12,13,15,6,8
  DW MODRND      ; RND without trig/log
  DB $FF
  DW NOUTRND,RL_RN
  DB 4,24,12,15,6
  DW MODWAT      ; ON CHANGE and YIELD
  DB 1
  DW NOUTWAT,RL_WA

; Itself, console, control and arrays.

  DB 4,26,12,14,16
  DW MODWAT      ; KEY
  DB 2
  DW NOUTKEY,RL_KY
  DB 2,27,1      ; itself, quantity
  DW 0           ; the table's end

; MclTab has one record per relocation
; class, numbered from 0 in this order:
; DW the word that holds where that code
; lies in the program, then DW the
; address the library assembled it at.
; mClass gives their difference, which
; a fixup of that class adds. Classes
; 12 to 14, the console, transfer and
; control modules, hold the delta
; itself, so their base is 0. NDELTAS
; has room for seven deltas, so no
; ModTab record lists more classes.

MclTab:
  DW NOUTLOAD,CB_LOAD
  DW NOUTERR,CB_QTY
  DW NOUTCORE,CB_CORE
  DW NOUTMW,CB_WORK
  DW NOUTDIV,CB_DIV
  DW NOUTOV,CB_OV
  DW NOUTFLO,CB_FLOOR
  DW NOUTCMP,CB_CMP
  DW NOUTI16,CB_I16
  DW NOUTLOG,CB_LOG
  DW NOUTLW,CB_LWORK
  DW NOUTFOR,CB_FOR
  DW RTDELTA,0
  DW GODELTA,0
  DW CTDELTA,0
  DW NOUTBIN,CB_BIN
  DW NOUTARR,CB_ARR
  DW NOUTSTR,CB_STR
  DW NOUTVAL,CB_DEC
  DW NOUTDVW,CB_DWORK
  DW NOUTDT,CB_DT
  DW NOUTIN,CB_IN
  DW NOUTFN,CB_FN
  DW NOUTMF,CB_MF
  DW NOUTRND,CB_RND
  DW NOUTUNA,CB_UNA
  DW NOUTWAT,16384
  DW NOUTKEY,17408

; The reference's error texts, which
; compile-time errors print and the
; generated error hooks carry. Each is
; stored without the " error IN " that
; ends them all, which ErrIn holds
; once. Each LEN is the whole text's
; length, ErrIn's included.

ErrIn:    DB    " ERROR IN "
ERRINLEN  EQU   $-ErrIn
SliceMsg: DB    "?NOT IMPLEMENTED"
SLICELEN  EQU   $-SliceMsg+ERRINLEN
CsynMsg:  DB    "?SYNTAX"
CSYNLEN   EQU   $-CsynMsg+ERRINLEN
CundMsg:  DB    "?UNDEF'D STATEMENT"
CUNDLEN   EQU   $-CundMsg+ERRINLEN
NiqMsg:   DB    "?ILLEGAL QUANTITY"
NIQLEN    EQU   $-NiqMsg+ERRINLEN
NovMsg:   DB    "?OVERFLOW"
NOVLEN    EQU   $-NovMsg+ERRINLEN
CufMsg:   DB    "?UNDEF'D FUNCTION"
CUFLEN    EQU   $-CufMsg+ERRINLEN
NtyMsg:   DB    "?TYPE MISMATCH"
NTYLEN    EQU   $-NtyMsg+ERRINLEN
NDivMsg:  DB    "?DIVISION BY ZERO"
NDIVLEN   EQU   $-NDivMsg+ERRINLEN
CfcMsg:   DB    "?FORMULA TOO COMPLEX"
CFCLEN    EQU   $-CfcMsg+ERRINLEN
LbDupMsg: DB    "?DUPLICATE LABEL"
LBDUPLEN  EQU   $-LbDupMsg+ERRINLEN
ClngMsg:  DB    "?NAME TOO LONG"
CLNGLEN   EQU   $-ClngMsg+ERRINLEN


BcDrive:  DB    "A:"
BcBase:   DB    "BASIC"

%IF PassNo
Exports:
  DB "BSSBASE EQU ",0
  DW Exports
  DW $-Exports
  DB $FF
%ELSE
%IF BSSBASE == $
%ELSE
  unstable
%ENDIF
%ENDIF
