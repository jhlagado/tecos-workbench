; TED start routines from stLoaf.

; A failed load clears SesWrk for
; StRest=1 or the error place and text
; for StRest=2, only with StTail0=0.
; Session persistence is attempted.
; staRtup jumps here with an error in A.
; Return to run with carry set and the
; error code in A. Clobber BC/DE/HL.

stLoaf:
  push af        ; runError prints this
                 ; code.

; Was the file named on the tail?

  ld a,(StTail0)
  or a
  jr nz,.lof2    ; A file named on the
                 ; tail wasn't the
                 ; session's.
  ld a,(StRest)
  dec a          ; 1, the work file at
                 ; its place.
  jr z,.lof1     ; StRest 1: the work
                 ; file is what failed.
  dec a          ; 2, the error's file.
  jr nz,.lof2    ; StRest 0: nothing of
                 ; the session's was
                 ; used.
  ld hl,SesFlg   ; StRest 2: the error's
                 ; file failed.
  res 4,(hl)     ; No error place is
                 ; held any more.
  xor a          ; And its text goes
                 ; with it.
  ld (SesTln),a
  jr .lof2       ; The rest of the flags
                 ; as for every failure.
                 ; The work file failed:
                 ; it is no longer one.

.lof1:
  ld hl,SesWrk   ; Blanks make it absent
                 ; for the next start.
  call stClrn

; Every failure drops what was to
; happen next.

.lof2:
  ld hl,SesFlg
  ld a,(hl)
  and $3F        ; Clears bits 6 and 7,
                 ; run pending and wait.
  ld (hl),a
  xor a          ; No chain or place
                 ; holds for the next
                 ; start.
  ld (SesFl2),a
  call stZfil    ; The record's bytes in
                 ; their final form.
  call stSwer    ; The session, and
                 ; TED.ERR's delete
                 ; after it.
  pop af         ; The error's code, for
                 ; runError.
  scf            ; run goes to runError.
  ret

; Puts blanks over the 11 bytes at HL,
; which makes a name absent. Takes HL.
; Returns HL after them. Changes B, HL.

stClrn:
  ld b,11        ; A name is always 11
                 ; bytes in Fcb form.


.clr1:
  ld (hl),' '    ; Blank means absent,
                 ; byte by byte.
  inc hl
  djnz .clr1
  ret

; Passes over the blanks and tabs at HL.
; Takes HL. Returns HL at the next byte
; and A that byte. Changes A, HL.

stBlk:
  ld a,(hl)      ; The byte under the
                 ; scan.
  cp ' '
  jr z,.blk1     ; A blank: one more to
                 ; pass.
  cp 9           ; Tab, read as a
                 ; blank.
  ret nz         ; Any byte but a tab
                 ; stops the scan. On to
                 ; the next byte.

.blk1:
  inc hl
  jr stBlk

; Reads a decimal at HL. Takes HL.
; Returns DE the number and HL after it,
; or carry past 65,535, past 5 digits or
; with no digit. Changes A, C, DE, HL.

stDec:
  ld de,0        ; The number so far.
  ld c,0         ; Counts the digits.
                 ; One digit each time
                 ; round.

.dec1:
  ld a,(hl)
  sub '0'
  cp 10          ; A wraps above 9 for
                 ; anything but a digit.
  jr nc,.dec9    ; Not a digit: the
                 ; number ends here.
  push hl        ; HL is needed for the
                 ; sum.
  ld h,d
  ld l,e         ; HL is a copy of DE,
                 ; the number so far.
  add hl,hl      ; Times 2, then 4.
  jr c,.dec8     ; Each carry below
                 ; means past 65,535.
  add hl,hl
  jr c,.dec8
  add hl,de      ; Times 5, then 10.
  jr c,.dec8     ; A 16-bit overflow
                 ; here too.
  add hl,hl
  jr c,.dec8     ; Past 65,535.
  ld e,a         ; The digit joins it.
  ld d,0
  add hl,de
  jr c,.dec8     ; The digit overflowed
                 ; it.
  ex de,hl       ; The total stays in
                 ; DE.
  pop hl
  inc hl
  inc c
  ld a,c
  cp 6           ; Under 6 digits so
                 ; far: go on.
  jr c,.dec1
  scf            ; A sixth digit is too
                 ; many.
  ret

; Too big: the saved pointer goes first.

.dec8:
  pop hl
  scf            ; Carry set: past
                 ; 65,535.
  ret

; The first byte past the digits.

.dec9:
  ld a,c
  cp 1           ; Carry only when there
                 ; were no digits.
  ret            ; A is the count of
                 ; digits, carry if
                 ; none.

; The line argument: cut from the tail
; into StLine, or left there for preCom
; to refuse. Only a valid number after
; the name is cut. Takes the command
; tail. Returns COMLEN at the name's end
; when it cut one. Changes A, BC,
; DE, HL.

stTail:
  ld a,(COMLEN)  ; The tail's length,
                 ; kept at 0080h.
  cp 127         ; Too long to hold the
                 ; 0: left for preCom.
  ret nc
  ld e,a
  ld d,0
  ld hl,COMSTA
  add hl,de      ; HL at the byte after
                 ; the tail.
  ld (hl),0      ; A 0 ends the tail for
                 ; the scans below.
  ld hl,COMSTA
  call stBlk     ; Any blanks ahead of
                 ; the name.
  call stDrvp    ; A drive before it?
  or a
  jr z,.tai1     ; None.
  ld (StDrvt),a  ; Kept for stDrvs.
  dec hl         ; Blanks over the X: so
                 ; preCom
  ld (hl),' '    ; sees the name alone.
  dec hl
  ld (hl),' '    ; The letter too.
  inc hl
  inc hl         ; Back at the name.
                 ; Scan the first word
                 ; as the filename.

.tai1:
  ld a,(hl)
  or a
  ret z          ; No more than a name:
                 ; no line to cut.
  cp ' '         ; The blank after the
                 ; name.
  jr z,.tai2
  inc hl
  jr .tai1

; Something may follow the name.

.tai2:

; The length the tail takes if a
; number follows.

  ld (StWend),hl
  call stBlk
  or a
  ret z          ; Only blanks follow.
  call stDec     ; Line number, DE, HL
                 ; after it.
  ret c          ; Not a number that
                 ; fits: preCom refuses
                 ; it.
  call stBlk     ; The byte after the
                 ; number's blanks.
  or a
  ret nz         ; More after the
                 ; number: refused too.
  ld a,d
  or e
  ret z          ; Line 0 is refused as
                 ; well.

; The line for stPlac.

  ld (StLine),de

; Cuts the tail back to the name alone.

  ld hl,(StWend)
  ld de,COMSTA   ; The tail's start, to
                 ; take from the end.
  rst $28        ; The name's end less
                 ; the tail's start.
  ld a,l
  ld (COMLEN),a  ; preCom sees the name
                 ; alone.
  ret

; Reads a drive before a name: A: to P:,
; folded. Takes HL at the name. Returns
; A the drive, 1 for A:, and HL past the
; colon, or A 0 and HL as it was.
; Changes A.

stDrvp:
  inc hl
  ld a,(hl)
  dec hl
  cp ':'         ; A colon second: a
                 ; drive letter first.
  jr nz,.drp0
  ld a,(hl)
  call comFold
  sub 'A'
  cp 16          ; A to P.
  jr nc,.drp0
  inc hl         ; Past the letter and
                 ; the colon.
  inc hl
  inc a          ; A: is drive 1.
  ret

; Not a drive: the name as it stands.

.drp0:
  xor a          ; No drive.
  ret

; The session's drive: the tail's when a
; name was typed, else the session's.
; Every file TED opens and every chained
; line takes it, the root's included.
; Takes StTail0, StDrvt and the session.
; Returns the session's drive set and
; the Fcb's drive byte. Changes A.

stDrvs:
  ld a,(StTail0)
  or a
  jr z,.drs3     ; A bare start keeps
                 ; what the session
                 ; holds.
  ld a,(StDrvt)  ; A typed name: its
                 ; drive, or the
                 ; current.
  ld (SesDrv),a

; And the Fcb's, whatever opens.

.drs3:
  ld a,(SesDrv)
  ld (Fcb),a     ; Read by loadFile and
                 ; by save.
  ret

; stLdrv records TED's load drive for
; chained commands. It reads the CCP
; byte at 0050h, where 1 means A:. A
; zero selects the startup drive using
; BDOS function 25. Returns LdrVl set,
; with 1 for A:. Changes A, BC, DE, HL.

stLdrv:
  ld a,($50)     ; The CCP's load drive,
                 ; or 0.
  or a
  jr nz,.ldr1    ; The CCP named the
                 ; drive.
  ld c,25        ; The current drive, 0
                 ; for A:.
  call callBdos
  inc a          ; 1 for A:, as 0050h
                 ; has it. The drive,
                 ; kept for bldTxt's
                 ; code 3.

.ldr1:
  ld (LdrVl),a
  ret
