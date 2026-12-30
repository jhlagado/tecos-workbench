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
; command CMDR.EXT gives its type, and
; comes back to the file, or with none
; views it.
; The line is built in the default
; DMA record, which function 47 takes.
; At most 3 prefix, 39 command, 27
; return and 1 terminator bytes.
;
; While the line is edited, RUNTXT has
; the InpLen bytes before the cursor.
; The rest ends at 00FEh with a space,
; bit 7 set. RUNTAIL holds the low byte
; of its start, so page zero is the gap
; between them and nothing else moves.

RUNTXT    EQU   DEFDMA+3
RUNMAX    EQU   39
RUNTAIL   EQU   $00FF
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

; Another file: the command CMDR.EXT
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
  ld (InpLen),a  ; the text so far
  ld hl,$FEA0    ; none after it
  ld (RUNTAIL-1),hl
  call draw      ; clear the last note
  ld a,(Keys)
  rrca
  jr nc,.key     ; Shift: to the start

.home:
  call runLeft
  jr nz,.home

.key:
  ld a,(InpLen)
  inc a          ; include the cursor
  call runScr
  call panKey
  jr z,.key      ; Help closed
  cp ESC
  ret z          ; nothing run
  ld de,RUNTXT
  cp CR
  jr z,.typed
  cp KLEFT
  call z,runLeft ; A: no key after it
  ld hl,RUNTAIL
  cp KRIGHT
  jr nz,.put
  ld l,(hl)
  ld a,(hl)      ; type it again
  ld l,LOW(RUNTAIL)
  or a
  jp m,.key      ; at the end
  inc (hl)

.put:
  ld b,a
  ld a,(hl)      ; less what follows
  add a,RUNMAX+2
  ld c,a
  ld a,b
  ld hl,InpLen
  call fldKey
  jr .key

; Join the two parts at Enter.

.typed:
  ld a,(InpLen)
  add a,e
  ld e,a
  call runRest
  dec de         ; DE: the text's end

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

; The byte before the cursor to after
; it. Z: none. A is no key for fldKey.
; Keeps BC and DE.

runLeft:
  ld hl,InpLen
  ld a,(hl)
  or a
  ret z
  dec (hl)
  add a,LOW(RUNTXT)-1
  ld l,a
  ld h,0
  ld a,(hl)
  ld l,LOW(RUNTAIL)
  dec (hl)       ; NZ
  ld l,(hl)
  ld (hl),a
  ld a,l         ; D7h to FDh
  ret

; The text after the cursor to DE, and
; the space that ends it.

runRest:
  ld hl,RUNTAIL
  ld l,(hl)
  jp text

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