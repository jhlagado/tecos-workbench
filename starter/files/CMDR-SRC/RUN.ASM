; CMDR's launch, included by cmdr.asm.
; Enter on .COM, .CMD, .SVC or .MN3
; hands the ROM one line and leaves. It
; makes the panel's drive current,
; runs the file and brings CMDR back
; to the same panels and file, as in
; B:!PROG.COM!A:CMDR B:PROG.COM A:
; The type is given so that no other
; file or command of the name runs.
; Type on the active drive. With
; Ctrl-Enter a program gets the
; other panel's file as its parameter.
; Shift-Enter offers only the file, with
; the cursor before its drive.
; Direct Enter on a script stops
; there. SHELL skips a marked return
; when an earlier piece opened one. It
; waits for a key after output or a
; failure.
; Enter on any other file runs the
; command TECOS.EXT gives its type, and
; comes back to the file, or with none
; views it.
; The line is built in the default
; DMA record, which function 47 takes.
; At most 3 prefix, 39 command, 27
; return and 1 terminator bytes.
;
; TN_EDIT uses the three prefix bytes
; for capacity, length and cursor until
; runEnd writes the drive and '!'.

RUNLEN    EQU   DEFDMA+1
RUNPOS    EQU   DEFDMA+2
RUNTXT    EQU   DEFDMA+3
RUNMAX    EQU   39
EXTCAP    EQU   1024

runKey:
  call enterMod
  push af        ; NZ: Ctrl or Shift
  rst panLd
  jr nz,.file
  pop af
  ret z          ; plain Enter, empty
  jr .blank

.file:
  pop af
  push af
  rrca
  jr c,.name     ; Shift with Enter
  call entAddr
  push hl        ; its entry
  ld de,8
  add hl,de
  ld (Nm),hl     ; type in the table
  ld de,ComTx    ; CMD last
  ld bc,3*256+4
  call nameIn
  jr nz,.data

.prog:
  ld de,RUNTXT
  pop hl
  call runSafe   ; the file, typed
  pop af
  jr nz,.args
  dec c          ; CMD last in nameIn
  jp z,runEnd    ; also at ROM prompt
  jp runBack     ; return if quiet

.args:

; The other panel's file, with its
; drive, as the parameter offered.

  ld a,SPACE
  ld (de),a
  inc de
  push de
  call other
  rst panLd
  pop de
  call nz,runName
  call act
  jr runFld

; Another file: the command TECOS.EXT
; gives its type, each $ the file with
; its drive. With no command, or one
; too long for the line, view it.

.data:
  pop hl
  call assoc
  jr c,.noCmd
  call expand
  jr nc,.built
  cp NBADN
  jp z,runBad    ; not in a command
  jr .noCmd

.built:
  pop af
  jr nz,runFld
  jp runBack     ; keep the drive

.noCmd:
  pop af
  jp z,edit

.blank:
  ld de,RUNTXT   ; no preset command
  jr runFld

; Shift: the file with its drive, and
; the cursor before them.

.name:
  pop af
  ld de,RUNTXT
  call runName
  jr runFld

runText:
  ld de,RUNTXT
  ld (de),a
  inc de

runFld:
  ld a,e
  sub LOW(RUNTXT)
  ld (RUNLEN),a
  ld a,RUNMAX
  ld (DEFDMA),a
  ld a,(Keys)
  rrca
  ld a,0         ; Shift: before drive
  jr c,.pos
  ld a,(RUNLEN)

.pos:
  ld (RUNPOS),a
  call draw      ; clear the last note

.redraw:
  xor a

.key:
  ld b,a         ; zero or a key
  call runPrm ; keeps B
; Keep the last cell for the busy
; mark when the cursor is at the end.
  ld hl,(RUNLEN) ; H cursor, L length
  ld a,b
  cp KRIGHT
  jr nz,.width
  inc h          ; Right may reach end

.width:
  ld a,h
  cp l
  ccf
  ld a,(Size)
  sbc a,3        ; after the prompt
  ld (de),a
  ld hl,DEFDMA
  ld c,TN_EDIT
  call TEC_SVC
  ret c          ; invalid field
  call runSend
  call panKey
  jr z,.redraw   ; Help closed
  cp ESC
  ret z
  cp CR
  jr nz,.key

  ld de,RUNTXT
  ld a,(RUNLEN)
  add a,e
  ld e,a
  xor a
  ld (de),a      ; inspect the line
  ld hl,RUNTXT

.space:
  ld a,(hl)
  inc hl
  cp SPACE
  jr z,.space
  or a
  ret z          ; no command to run
  ld a,$1E       ; follow the drive
  jr runGo

; End the line at DE with CMDR and both
; drives, give the screen back and
; hand the line over. Function 47
; returns only for a line it refuses.

runBack:
  ld a,$1F       ; keep the drive

runGo:
  push af        ; return marker
  ld a,'!'
  ld (de),a
  inc de
  call exeAt
  ld hl,BackTx
  ld bc,5
  ldir           ; CMDR and a space
  xor a
  call runPan    ; the left panel
  ld a,SPACE
  ld (de),a
  inc de
  ld a,1
  call runPan    ; and the right
  pop af
  ex de,hl
  ld (hl),SPACE
  inc hl
  ld (hl),a
  inc hl
  ex de,hl

runEnd:
  xor a
  ld (de),a      ; the line's end
  call act
  ld de,DEFDMA
  call runDrv
  ld a,'!'
  ld (de),a
  call leave
  call dmaDef
  ld c,47
  call BDOS
  jp done

; F4 ignores associations. Compare
; the type without attribute bits.

runEdit:
  ld hl,Fcb+9
  ld de,BasicTx
  ld b,3
  call nameEq
  ld hl,BasicTx
  jr z,runTool
  ld hl,TedTx
  jr runTool

runHex:
  ld hl,HexTx

runTool:
  ld de,RUNTXT
  call exeAt
  call text      ; and a space
  call runName
  jp runBack

; The command at HL to RUNTXT, each $
; the current file with its drive. NC:
; A its length and DE its end. CY: A
; the note for too long, no file for a
; $ or a name with a separator in it,
; or zero for no command. A name put in
; is not read again for a $.

expand:
  ld de,RUNTXT

.cmd:
  ld a,e
  cp LOW(RUNTXT)+RUNMAX+1
  ld a,NBIG
  ccf
  ret c          ; too long
  bit 7,(hl)
  scf
  ret nz         ; not text: refused
  ld a,(hl)
  inc hl
  cp TAB
  jr nz,.chr
  ld a,SPACE     ; a tab: a space

.chr:
  cp SPACE
  jr c,.built    ; the line's end
  cp '$'
  jr z,.name
  ld (de),a
  inc de
  jr .cmd

.name:
  push hl
  push de
  rst panLd
  ld a,1         ; No files
  scf
  jr z,.no
  call entAddr
  call safe

.no:
  pop de
  call nc,runName  ; NC after it
  pop hl
  ret c
  jr .cmd

.built:
  ld a,e
  sub LOW(RUNTXT)
  cp 1           ; CY: nothing there
  ret

; At DE panel A's drive and a colon,
; then its file's name when it is the
; active one.

runPan:
  ld b,a
  call panA
  call runDrv
  ld a,(Active)
  cp b
  ret nz
  jr runCur

; The current file with its drive.

runName:
  call runDrv

runCur:
  push de
  rst panLd
  jr nz,.file
  pop de
  ld a,'?'       ; select empty panel
  jr putA

.file:
  call entAddr
  pop de

; Reject shell separators in any file
; name, including the return selection.
; Abort the whole line before BDOS 47.

runSafe:
  call safe
  jp nc,nameAt

runBad:
  ld sp,StkTop
  call act
  ld a,NBADN
  ld (Shown),a
  jp main

; CY and A NBADN: the name at HL holds
; a separator. Keeps HL.

safe:
  push bc
  push hl
  ld a,'!'
  call wildCh
  pop hl
  push hl
  ld a,'&'
  call nc,wildCh
  ld a,NBADN     ; for either one
  pop hl
  pop bc
  ret

exeAt:
  ld a,(ExeDrv)
  jr drvAt

; At DE IX's drive letter and a colon.

runDrv:
  ld a,(ix+PDRV)

; At DE drive A's letter and a colon.

drvAt:
  add a,'A'
  ld (de),a
  inc de
  ld a,':'

putA:
  ld (de),a
  inc de
  ret
