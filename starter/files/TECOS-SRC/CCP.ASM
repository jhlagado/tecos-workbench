; Portable CP/M Console Command
; Processor, CP/M 2.2 interface profile.
;
; This is an independent implementation
; against the public CP/M interfaces and
; reviewed black-box CCP fixtures.
;
; Tecos ROM-resident adaptation (see
; PROVENANCE.md). The code and text are
; in ROM; the command buffers, scratch
; FCBs and stack are in src/ram.asm. The
; transient ceiling is the page of the
; BDOS entry jump (the byte at 0007h),
; rather than the CCP origin.

CCPBAS:

BDOS EQU $0005
WBOOT EQU $0000
CURDSK EQU $0004
FCBONE EQU $005C
FCBTWO EQU $006C
CMDTAIL EQU $0080
TPA EQU $0100
MN3ORG EQU $4000 ; an MN3 file's load
MN3STK EQU $0880 ; and its stack top

; RCFAIL=FF00h: this CCP's chosen
; failure code in function 108's shared
; slot.

RCFAIL EQU 255*256

; Enter on cold/warm boot with C holding
; page zero's drive byte: only its low
; nibble is read. Use stack CSTKTOP.
; Validate the drive through
; MAXDRV/DRVIDX and fall back to A when
; unavailable. Save BOOTDRV, set
; one-shot WRFLAG for BDOS 13's
; dirty/checksum reset and select
; non-A BOOTDRV with function 14.
; The user number is 0: warm boot
; cleared it with the BDOS's state.
; Returned reset/selection errors stay
; in the retry console. Join STARTED
; only with valid disk defaults. This
; entry does not return.

CCPENT:
  ld sp,CSTKTOP
  ld a,c
  and $0F        ; saved drive nibble
  cp MAXDRV
  jr nc,CCPDA    ; invalid drive -> A
  ld e,a
  ld d,0
  ld hl,DRVIDX   ; drive-to-volume index
  add hl,de
  ld a,(hl)      ; 0: no mounted volume
  or a
  ld a,e         ; LD keeps flags
  jr nz,CCPDR

CCPDA:
  xor a

CCPDR:

  ld (BOOTDRV),a
  ld hl,WRFLAG   ; dirty/checksum reset
  ld (hl),$FF    ; one-shot WRFLAG
  ld a,$FF
  ld (ERRMODE),a ; bootstrap errors return

CCPRST:
  ld c,13        ; 13: reset disks
  call BDOS
  inc a          ; FFh: reset failed
  jr z,CCPRERR
  xor a
  ld (ERRMODE),a ; normal startup policy
  ld a,(BOOTDRV)
  or a
  jr z,CCPRDY    ; A already selected
  ld e,a
  ld a,$FF
  ld (ERRMODE),a ; selection can fail too
  ld c,14        ; 14: restore drive
  call BDOS
  inc a
  jr nz,CCPRDY

; No command, shell or program starts
; after a failed login.
; Discard only command continuation and
; all login bits, not dirty data.
; Cold startup stays pending in CHPOS
; until saved-drive selection succeeds.
; APIs 9/1 need no default disk pointers
; and keep their normal hook/reentry and
; maintenance rules. No SDINIT here.

CCPRERR:
  ld hl,0
  ld (LOGINV),hl
  ld (WARMV),hl
  ld hl,CHPOS
  set 1,(hl)     ; startup stays pending
  ld de,RSTERR
  call PUTSTR

CCPRKEY:
  ld c,1
  call BDOS
  cp CR          ; LF/other keys don't retry
  jr nz,CCPRKEY
  jr CCPRST      ; nonrecursive explicit retry

CCPRDY:
  xor a
  ld (ERRMODE),a ; ordinary command policy

; Once each warm boot: if the lowest
; resident's execution record has state
; bit 2, set by the service before its
; exit, clear the bit and remove the
; service as UNLOAD does. A refusal
; leaves it installed, the bit clear.

  ld a,(SVCHEAD)
  ld h,a         ; none: page zero,
  call EXMAG     ; 0019h zero at warm
                 ; boot, so no record
  jr nz,STARTED  ; no execution record
  inc l          ; the state byte
  bit 2,(hl)     ; remove at warm boot?
  res 2,(hl)     ; RES keeps Z
  call nz,SVCUNL

; A command ended. If the shell asked
; for a program (SH_RUN) and nothing
; dropped it, start that program on the
; row the shell left. Otherwise start a
; row for the next prompt or echo.
; TN_FRESH's bit, STPOS bit 4, skips the
; row once and is cleared here.

STARTED:
  ld hl,CHPOS
  ld a,(hl)
  and $12        ; run, and not dropped?
  cp $10
  jr nz,stRow
  ld (hl),0
  ld hl,(ShRun)
  jp runPiece

stRow:
  ld hl,STPOS
  bit 4,(hl)     ; screen just cleared?
  res 4,(hl)     ; RES keeps Z
  call z,newRow

; Load the selected shell, which decides
; what runs next. With none, take the
; rest of a line or prompt for one. Each
; line's output starts a new page.

MAINLOOP:
  ld sp,CSTKTOP  ; discard leftover
                 ; stack
  ld hl,0
  ld (PgLine),hl
  call SAVEDRV   ; the drive, at 0004h
  xor a
  ld (HFLAG),a   ; no history yet
  ld a,(STPOS)
  rrca
  jp c,shLoad

; The recovery prompt: a drive or a
; named program, and ! between them, so
; that a program can return to another
; through function 47.

  xor a
  ld (STFLAG),a  ; typed, not startup
  ld (ShCnt),a
  ld hl,CHPOS
  ld a,(hl)
  ld (hl),0
  bit 1,a
  jr nz,recAsk   ; the rest is dropped
  ld hl,CMDTXT
  rrca
  jr c,recPiece  ; a function 47 line
  ld hl,(ShNext)
  ld a,h
  or a
  jr nz,recPiece ; the next piece

recAsk:
  ld a,(CURDSK)
  ld e,a
  call drvVol
  ld e,'>'
  call PUTCHAR
  ld a,$FF
  ld (HFLAG),a   ; a prompt's line
  ld de,CMDBUF
  ld c,10
  call BDOS

MLGOT:
  ld hl,CMDLEN
  ld e,(hl)
  ld d,0
  inc hl
  push hl
  add hl,de
  ld (hl),d      ; end it with a zero
  pop hl

; One piece at HL: fold it to upper
; case, end it at a ! and keep the place
; after that, or zero, in ShNext.

recPiece:
  push hl

recChar:
  ld a,(hl)
  or a
  jr z,recLast
  cp '!'
  jr z,recCut
  cp 'a'
  jr c,recNext
  cp 'z'+1
  jr nc,recNext
  and $DF        ; ASCII uppercase
  ld (hl),a

recNext:
  inc hl
  jr recChar

recCut:
  ld (hl),0
  inc hl
  jr recSet

recLast:
  ld h,a         ; nothing after it

recSet:
  ld (ShNext),hl
  ld hl,0        ; new command success
  ld (PRGCODE),hl
  pop hl
  call SKIPSP
  or a
  jp z,STARTED   ; an empty piece
  sub 'A'
  cp 16          ; A..P?
  jp nc,runPiece
  ld e,a         ; possible drive 0..15
  push hl
  inc hl
  ld a,(hl)
  cp ':'
  jr nz,recName
  inc hl
  call SKIPSP    ; drive-only suffix
  or a

recName:
  pop hl
  jp nz,runPiece
  call VFLUSH    ; write-behind moves
  ld a,e
  ld (BOOTDRV),a
  ld c,14        ; 14: select drive
  call BDOS
  call SAVEDRV   ; save selected drive

TOSTART:
  jp STARTED

; A new row, unless the console is the
; LCD with the cursor at column 0 of a
; blank row: a blank row would cost one
; of its four. Service TN_LINE. Changes
; AF/BC/DE/HL.

newRow:
  call LCDMINE
  call z,LCFRESH
  ret z          ; A=0 or a space

STCRLF:
  ld de,CRLFMSG
  jp PUTSTR

; Put the BDOS back in user area 0 and
; save the prompt's drive at 0004h. A
; service's INIT or REMOVE returns here
; with no warm boot, so the area is
; cleared directly. BDOS
; 25 gives the drive, stored whole: the
; user nibble is zero. Return the drive
; in A. BC/DE/HL/F may change.

SAVEDRV:
  xor a
  ld (USERNO),a  ; the prompt's area 0
  ld c,25        ; 25: logical default
  call BDOS
  ld (CURDSK),a  ; drive, user nibble 0
  ret

; Load the shell from SYSTEM and enter
; it with an empty tail. ShCnt nonzero
; tells it so, and it clears ShCnt when
; it waits for a line or runs one.
; Three loads in a row that do neither
; end its selection, so a shell that
; fails at once can't loop. A disk error
; during the load counts as one.

shLoad:
  ld hl,ShCnt
  inc (hl)
  ld a,(hl)
  cp 4
  jr nc,shFail
  ld hl,ShName
  call sysLoad
  jp nc,CMDRUN

; No usable shell: say so, then run
; Commander from SYSTEM. With neither,
; ask for the card to be repaired and
; prompt for a program.

shFail:
  call shDrop
  ld hl,TcName
  call sysLoad
  jp nc,CMDRUN
  ld de,FIXMSG
  call PUTSTR
  jr TOSTART

; End the selection with its script and
; line, and print SHELL.COM?.

shDrop:
  ld a,$80       ; no shell selected
  ld (STPOS),a
  xor a
  ld (CHPOS),a
  ld (STFLAG),a
  ld (ShCnt),a
  ld (ShNext+1),a
  ld (SOPEN),a
  ld hl,DEFDMA
  ld (CURDMA),hl
  ld hl,ShName
  jp putBad

ShName:   DB    "SHELL.COM",0
TcName:   DB    "CMDR.COM",0

; Load the COM named at HL from SYSTEM,
; its tail empty. Carry: missing, empty,
; or too large.

sysLoad:
  call CMDPARSE
  ld (ARGSTRT),hl
  ld a,(ShSys)
  ld (CMDFCB),a
  call LOADCOM
  ret c
  ld hl,(LOADTOP)
  dec h
  ld a,h
  or l
  ret nz         ; NC: something loaded
  scf
  ret

; Run the zero-ended piece at HL, in
; upper case: print a newline and parse
; the first word into CMDFCB, its
; delimiter kept in ARGSTRT. Require an
; unambiguous name before the type picks
; the COM, SVC or MN3 loader.

runPiece:
  push hl
  call STCRLF    ; command output
                 ; newline
  pop hl
  call SKIPSP
  ld (CMDSTRT),hl
  call CMDPARSE  ; first word -> CMDFCB
  ld (ARGSTRT),hl
  call UNAMBIG   ; reject empty/wildcard
  jr c,TOBAD

; Exact type SVC enters the loader's
; SVCRUN: it enters a service that is
; in, or installs the file, read as a
; COM is, from system if no drive is
; named (SVCGO's svcFind). CMDCOM
; checks every other explicit type
; before loading application memory.

  ld de,SvcType
  call typeIs
  jr nz,CMDCOM
  jp SVCRUN

; A bare name with no file staged
; (SVCRC=4) is NAME.MN3, found as a COM
; is. The word is parsed again, since a
; search may have moved its drive to
; SYSTEM. With none, the shell looks for
; a script of the name.
; A failed install is quiet only for a
; startup line (STFLAG nonzero) with
; SVCRC=1 and SVCRA=TN_ENODV: INIT found
; no device. PRGCODE stays 0, so a
; following & piece runs. Typed input
; and other failures enter BADCMD.

SVCFAIL:
  ld a,(SVCRC)
  cp 4
  jr nz,SVCF1    ; a file was staged
  ld hl,(CMDSTRT)
  call CMDPARSE  ; the word again
  ld a,(CMDFCB+9)
  cp SPACE
  jr nz,TOBAD    ; NAME.SVC: refused
  ld hl,Mn3Type
  call typeSet
  call openCmd
  jr nc,mn3Load
  ld a,4         ; no file of the name
  jp refuse

TOBAD:
  jp BADCMD

SVCF1:
  ld hl,(SVCRC)  ; L=status, H=INIT A
  ld a,(STFLAG)  ; startup-line flag
  and h          ; startup gates INIT A
  xor TN_ENODV   ; compare absent-device
  dec l          ; require SVCRC=1
  or l           ; both conditions zero
  jr nz,TOBAD
  jp TOSTART     ; normal newline entry

; Load a COM image. A blank type tries
; COM and SVC, then MN3 in SVCFAIL. Type
; MN3 runs a MON-3 program. Reject other
; explicit types before LOADCOM changes
; memory; scripts are the shell's. The
; parser left-aligns and pads the type.
; Call LOADCOM on the named/default
; drive. Carry clear enters CMDRUN.
; Carry/NZ rejects unloadable input.
; Carry/Z, retry on the system drive
; only for an unqualified name when
; the current drive differs.

CMDCOM:
  ld a,(CMDFCB+9)
  cp SPACE
  jr z,COMBARE   ; search bare names
  ld de,ShName+6    ; COM
  call typeIs
  jr z,COMTYPE
  ld de,Mn3Type
  call typeIs
  jr nz,TOBAD

; An MN3 file is a MON-3 program: raw
; code for 4000h, entered at its first
; byte. It is found as a COM file is and
; runs under the resident MON3 service,
; whose first entry installs RST 10h.
; Without the service, or if RST 10h is
; another program's, the reply is MON3?.
; An empty file is refused. Services
; stay above SVCFLOOR, past 4000h.

  call openCmd
mn3Load:         ; carry clear: open
  ld hl,MN3ORG
  call nc,LOADLOOP
  jr c,TOBAD     ; absent or too big
  ld hl,(LOADTOP)
  ld a,h
  sub HIGH(MN3ORG)
  or l
  jr z,TOBAD     ; nothing loaded
  call PREPPAGE  ; arguments/FCBs/DMA
  ld a,(CMDFCB)
  ld (PZLDRV),a  ; the program's drive
  ld de,Mon3Name
  ld bc,1*256+TN_FIND
  call TEC_SVC
  call nc,VHLJP  ; activate MON-3
  jr c,noMon3

; MON-3's stack, with a return to warm
; boot, which takes RST 10h away again.

  ld sp,MN3STK
  ld hl,WBOOT
  push hl
  ld h,HIGH(MN3ORG)
  jp (hl)

noMon3:
  ld hl,Mon3Name    ; the word to report
  ld (CMDSTRT),hl
  ld a,$40       ; the shell prints it
  jp refuse

SvcType:  DB    "SVC"
Mn3Type:  DB    "MN3"
Mon3Name: DB    "MON3    "

COMTYPE:
  call SETCOM
  call LOADCOM
  jp c,BADCMD
  jr CMDRUN

; A name without a dot tries COM before
; SVC. Keep its original drive because
; openCmd retries on system. Failed COM
; read must not fall through to SVC.

COMBARE:
  ld hl,(CMDSTRT)

CBDOT:
  ld a,(hl)
  cp '.'
  jr z,COMTYPE   ; trailing dot: COM only
  or a
  jr z,CBLOOK
  cp SPACE
  jr z,CBLOOK
  inc hl
  jr CBDOT

CBLOOK:
  ld a,(CMDFCB)
  push af
  call SETCOM
  call LOADCOM
  pop bc         ; B = original drive
  jr nc,CMDRUN
  jr nz,BADCMD   ; found but unloadable
  ld a,b
  ld (CMDFCB),a
  ld hl,SvcType
  call typeSet
  jp SVCRUN

SETCOM:
  ld hl,ShName+6    ; COM

typeSet:
  ld de,CMDFCB+9
  ld bc,3
  ldir
  ret

typeIs:
  ld hl,CMDFCB+9
  ld b,3
  jp tsMatch

; COM lookup keeps the established
; current then system policy. Carry/Z
; means absent. Carry/NZ means a found
; file failed loading. No later type
; may hide that failure.

openCmd:
  call DOSSEQ    ; open CMDFCB
  DB 15
  inc a
  jr z,.miss
  or a           ; found, carry clear
  ret
.miss:
  ld hl,CMDFCB
  ld a,(hl)
  or a
  jr nz,COMNONE  ; explicit drive
  call sysDrv
  ld (hl),a
  dec a
  ld hl,PZDU
  cp (hl)
  jr z,COMNONE
  jr openCmd

COMNONE:
  xor a
  scf
  ret

; After a successful load, PREPPAGE
; publishes argument FCBs, tail and
; default DMA. Copy CMDFCB's drive byte
; to PZLDRV (0=current, 1=A, etc). Set
; SP=CSTKTOP, push WBOOT and jump to
; TPA=0100h with A=STFLAG, FFh for a
; startup line and 0 otherwise. The
; normal final RET warm boots through
; 0000h. CMDRN1 takes another entry in
; HL: SVCENT enters a service's
; execution entry by it.

CMDRUN:
  ld hl,TPA      ; transient entry

CMDRN1:
  push hl        ; the entry
  call PREPPAGE  ; arguments/FCBs/DMA
  ld a,(CMDFCB)  ; source FCB drive byte
  ld (PZLDRV),a  ; publish loaded drive
  pop de         ; the entry
  ld hl,(CVSLOT) ; an armed launch
  ld a,h
  or l
  call nz,COMHOOK

; The transient's two-byte return word
; is outside default DMA (0080h..00FFh).
; CCPSTN=56 leaves 54 bytes below it
; before the stack base.

  ld sp,CSTKTOP
  ld hl,WBOOT    ; 0000h warm-boot hook
  push hl
  ex de,hl       ; HL = the entry
  ld a,(STFLAG)  ; FFh: a startup line
  jp (hl)        ; transient or service

; Call BDOS function n, the byte after
; the CALL, on CMDFCB, and return past
; that byte. Returned values follow
; BDOS, including A=L and B=H.
; READSRC's terminal CALL/byte/RET holds
; one extra return word.

DOSSEQ:
  ex (sp),hl
  ld c,(hl)
  inc hl
  ex (sp),hl
  ld de,CMDFCB
  jp BDOS

; Parse a reference from HL into
; CMDFCB through PARSEFCB. If PARSEFCB
; returns carry, enter BADCMD. Otherwise
; return with HL at the delimiter.
; Empty/ambiguous names need separate
; UNAMBIG validation.

CMDPARSE:
  ld de,CMDFCB

  call PARSEFCB
  ret nc         ; valid parse

; Refuse the command, A the event bit
; that gives the shell the reason: 4 no
; file of the name, 20h refused, 40h no
; MON3 service. Set PRGCODE=RCFAIL
; (FF00h), which skips a following &
; piece. A selected shell reports it.
; Otherwise print the word at (CMDSTRT).

BADCMD:
  ld a,$20

refuse:
  ld (CHPOS),a
  ld hl,RCFAIL
  ld (PRGCODE),hl
  ld a,(STPOS)
  rrca
  jp c,MAINLOOP  ; on this row
  ld hl,(CMDSTRT)
  call putBad
  jp STARTED

; Print the word at HL up to a space or
; zero, then a question mark and a new
; line. PUTCHAR preserves HL.

putBad:
  ld a,(hl)
  or a
  jr z,badEnd
  cp SPACE
  jr z,badEnd
  ld e,a
  call PUTCHAR
  inc hl
  jr putBad

badEnd:
  ld e,'?'
  call PUTCHAR
  jp STCRLF

; Load CMDFCB through public BDOS
; FCB/DMA calls. Open with function 15:
; Classify FFh open as carry/Z without
; inspecting H. Other results start at
; 0100h.
; Read 128-byte records through READSRC,
; saving the destination pointer. Stop
; at the page-aligned BDOS ceiling from
; 0007h. LOADLIM probes in scratch.
; Nonzero read status enters LOADEND.
; Success publishes LOADTOP through
; LOADOK. Changes BC/DE/HL. A/flags
; follow the result path.

LOADCOM:
  call openCmd
  ret c
  ld hl,TPA      ; TPA first record

LOADLOOP:

