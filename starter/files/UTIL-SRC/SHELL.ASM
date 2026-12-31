; SHELL.COM, the command language. The
; ROM loads it whenever a program ends.
; It runs its own commands here and
; returns to the ROM only to have a
; program started.
; Run as a program it selects itself,
; or runs the one command in its tail.

%INCLUDE "../src/abi.inc"
%INCLUDE "../src/shell.inc"

BDOS      EQU   $0005
IOBYTE    EQU   $0003
CURDSK    EQU   $0004
LDRIVE    EQU   $0050
FCBONE    EQU   $005C
DEFDMA    EQU   $0080
CR        EQU   13
LF        EQU   10
TAB       EQU   9
SPACE     EQU   32

  ORG $0100

; SH_TOP is the first byte beyond the
; loaded records. Keep the refusal path
; entirely in the first record. SH_COUNT
; is zero unless the ROM loaded this as
; the shell.

start:
  ld hl,(SH_TOP)    ; first byte beyond
  ld de,ImageEnd    ; required end
  or a
  sbc hl,de      ; loaded end - image
  jr c,shortCOM  ; first record intact
  ld sp,STKTOP   ; transient stack
  ld a,(SH_COUNT)
  sub 1          ; zero for program?
  sbc a,a
  ld (Mode),a    ; 0 shell, FFh program
  jp z,shellRun  ; selected shell

; A program: its tail, one command. The
; tail is copied, as the commands use
; its record.

  ld hl,DEFDMA   ; tail record
  ld c,(hl)      ; tail length
  ld b,0
  ld de,LBUF     ; private copy
  inc hl         ; past count
  ld a,c
  or a
  jr z,.end      ; no bytes to copy
  ldir           ; copy before I/O

.end:
  xor a
  ld (de),a      ; terminate tail
  ld hl,LBUF
  call SKIPSP    ; first word
  ld (PIECE),hl
  or a
  jr z,select    ; select shell
  ld de,RAWTAB
  call lookUp    ; raw text commands
  ld de,SHTAB
  call lookUp    ; other built-ins
  call CRLF
  jr BADW        ; unknown command

; As the shell, end the ROM's retries:
; it reports this and runs Commander.

shortCOM:
  ld a,(SH_COUNT)
  or a
  jr z,.say      ; direct invocation
  ld a,3         ; end load retries
  ld (SH_COUNT),a
  jp 0           ; back to ROM

.say:
  ld de,shortMsg
  ld c,9         ; stay in record one
  call BDOS
  ld de,$FF00    ; failure code
  ld c,108
  jp BDOS        ; publish and return

shortMsg: DB    "SHELL.COM too short$"

; No tail: SYSTEM's SHELL.COM selects
; the shell. A copy on another drive
; does nothing.

select:
  ld a,(LDRIVE)  ; the drive it's from
  or a
  jr nz,.drive   ; explicit drive
  ld a,(CURDSK)
  inc a          ; one-based

.drive:
  ld b,a         ; launch drive
  ld a,(SH_SYS)
  cp b
  jp nz,0        ; only from SYSTEM
  ld hl,SH_STATE
  set SHB_SEL,(hl)  ; select this shell
  res SHB_EXIT,(hl)
  jp 0           ; warm boot

; Refuse the word at PIECE.

BADW:
  ld hl,(PIECE)  ; offending word
  call putWord
  ld a,b
  cp 11          ; fit the suffix?

badMiss:
  ld de,QMSG
  jr c,ERRMSG
  call CRLF
  ld de,NotFound
  jr ERRMSG

putWord:
  ld b,0

badChar:
  ld a,(hl)
  cp SPACE+1     ; end or whitespace?
  ret c
  call putA      ; echo this byte
  inc b
  inc hl
  jr badChar     ; next character

; A command's error text at DE, then
; FF00h.

ERRMSG:
  call PUTS      ; error text
  call CRLF

FAILED:
  call failCode  ; mark failed

; A command ends. The shell starts a
; new row and goes on with the line, the
; script or the prompt. A program ends,
; and the ROM starts the row.

BDONE:
  ld a,(Mode)
  or a
  jp nz,0        ; program returns
  ld c,TN_LINE
  call TEC_SVC   ; next output row
  jp nextCmd     ; resume shell

; The same with the cursor already on
; the row the prompt is to take.

sameRow:
  ld a,(Mode)
  or a
  jp z,nextCmd   ; prompt in place
  ld c,TN_FRESH  ; suppress extra LF
  call TEC_SVC
  jp 0

; Publish FF00h, which skips a piece
; after an &.

failCode:
  ld de,$FF00    ; failure value

setCode:
  ld c,108       ; program result
  jp BDOS

; The prompt follows on the top row.

cls:
  call putCls
  jr sameRow

ClsMsg:   DB    27,"[H",27,"[2J$"
QMSG:     DB    " not found$"
NotFound: DB    "Not found$"

; The commands: each keyword, its last
; byte with bit 7 set, and its handler,
; entered with HL after the word. A zero
; ends a table. RAWTAB's take the rest
; of the piece in its own case.

RAWTAB:
  DB "ECH",'O'+$80
  DW echo
  DB "PAUS",'E'+$80
  DW pause
  DB 0

SHTAB:
  DB "WELCOM",'E'+$80
  DW welcome
  DB "COP",'Y'+$80
  DW CMDCOPY
  DB "DE",'L'+$80
  DW cmdDel
  DB "SERVICE",'S'+$80
  DW CMDSVC
  DB "DI",'R'+$80
  DW CMDDIR
  DB "VIE",'W'+$80
  DW cmdView
  DB "TYP",'E'+$80
  DW CMDTYPE
  DB "MOV",'E'+$80
  DW cmdMove
  DB "CL",'S'+$80
  DW cls
  DB "C",'D'+$80
  DW cd
  DB "CO",'N'+$80
  DW con
  DB "UNLOA",'D'+$80
  DW unload
  DB "EXI",'T'+$80
  DW exit
  DB 0

; Keep the variables below 2360h, then
; 512 directory nodes, a 36-byte FCB and
; 64 bytes of stack below the TPA floor.
; LBUF covers the last eight nodes. Each
; command has parsed it before it scans.

DBASE     EQU   $2360
CFCB      EQU   DBASE+$2140
CFEX      EQU   CFCB+12
STKTOP    EQU   CFCB+36+64
LBUF      EQU   CFCB-128

%INCLUDE "shellrun.asm"
%INCLUDE "shellscr.asm"
%INCLUDE "shellkey.asm"
%INCLUDE "shellio.asm"
%INCLUDE "shellvol.asm"
%INCLUDE "shellcon.asm"
%INCLUDE "shellcmd.asm"
%INCLUDE "shellops.asm"
%INCLUDE "shelldir.asm"
%INCLUDE "shelltab.asm"

ImageEnd:

; Variables, not in the file.

Mode      EQU   ImageEnd
SLoad     EQU   Mode+1
PIECE     EQU   SLoad+1
FCBBASE   EQU   PIECE+2
ConOld    EQU   FCBBASE+2
CdDrv     EQU   ConOld+1
CdIdx     EQU   CdDrv+1
CdOn      EQU   CdIdx+1
CdList    EQU   CdOn+1
CdName    EQU   CdList+1
CdDesc    EQU   CdName+11
CdOnDr    EQU   CdDesc+14
CdLabel   EQU   CdDesc+16
DDRV      EQU   CdDesc+32
DNUM      EQU   DDRV+1
DTOT      EQU   DNUM+2
DIGB      EQU   DTOT+3
DPASS     EQU   DIGB+9
HMAP      EQU   DPASS+1
Syntax    EQU   HMAP+16
DCLR      EQU   Syntax+2-DNUM
Target    EQU   DLINK+2
Backup    EQU   CdDesc
Action    EQU   CdDrv
Replace   EQU   CdIdx
ByName    EQU   CdOn
All       EQU   CdList
Here      EQU   CdName
Left      EQU   Here+2
Local     EQU   Left+2
AskSt     EQU   Local+1
AskMsg    EQU   AskSt+1
VolMap    EQU   CdName
VolStart  EQU   CdName+2
