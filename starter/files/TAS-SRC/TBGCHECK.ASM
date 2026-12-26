; TAS tbg routines from tsChk.

; tsChk writes an index entry to the
; spool before a line's first statement,
; 32 statements or 512 bytes of records
; after the last.

tsChk:
  ld a,(SINCE)
  cp 32
  jr nc,.make
  ld hl,(LSTART)
  ld de,(LCHK)
  or a
  sbc hl,de
  ld a,(LCHK+2)
  ld b,a
  ld a,(LSTART+2)
  sbc a,b
  jr nz,.make
  ld a,h
  cp 2
  ret c

.make:
  ld hl,LSTART
  ld de,LCHK
  call mv3       ; Three bytes.
  xor a
  ld (SINCE),a
  ld hl,(NCHK)
  inc hl
  ld (NCHK),hl
  call fileNo    ; The entry, from STA.
  ld (IDXF),a
  ld hl,STA
  ld a,'I'
  jp spl16

; fileNo gives A the number of the file
; being read, and HL its place in FSTK,
; which lies within a page.

fileNo:
  ld a,(DEPTH)
  add a,LOW(FSTK)
  ld l,a
  ld h,HIGH(FSTK)
  ld a,(hl)
  ret

; maskOf gives A the case of the B
; characters at DE: bit n set for a
; small letter at n. Changes B and DE.

maskOf:
  push hl
  ld hl,1        ; L: the bit, H: the
                 ; mask.

.char:
  ld a,(de)
  inc de
  sub 'a'
  cp 26
  jr nc,.cap
  ld a,h
  or l
  ld h,a

.cap:
  sla l
  djnz .char
  ld a,h
  pop hl
  ret

; refOf gives BC the reference to the
; record at HL as spelt at DE, and A its
; case, NZ when that differs from the
; name's. Keeps HL.

refOf:
  push hl
  push de
  call nameLen   ; B: its length.
  pop de
  call maskOf
  ld de,RNUM
  add hl,de
  ld c,(hl)
  inc hl
  ld b,(hl)
  inc hl
  cp (hl)        ; RCASE.
  pop hl
  ret z
  set 6,b
  ret

; recNum numbers a new record at HL,
; global or private as C's FLPRIV says,
; and notes its case as spelt at NAMEAT.
; Keeps HL and C.

recNum:
  push hl
  ld de,RNUM
  add hl,de
  ex de,hl
  ld hl,GNUM
  bit 3,c
  jr z,.glob
  ld hl,PNUM

.glob:
  ld a,(hl)      ; The next number.
  ld (de),a
  inc de
  inc (hl)
  inc hl
  ld a,(hl)
  jr nz,.same
  inc (hl)

.same:
  bit 3,c
  jr z,.high
  or $80         ; A private's.

.high:
  ld (de),a
  inc de
  push de
  ld a,(NAMLEN)
  ld b,a
  ld de,(NAMEAT)
  call maskOf
  pop de
  ld (de),a
  pop hl
  ret

; tsHead clears the buffers and starts a
; record of kind A, its count 0; tsHd0
; only starts it.

tsHead:
  call tsClr

tsHd0:
  call hdByte
  xor a
  jp hdByte

; tsClr empties the record being built.
; Keeps HL.

tsClr:
  push hl
  ld hl,FLDBUF
  ld (FLDP),hl
  ld hl,HDBUF
  ld (HDP),hl
  pop hl
  ret

; tsLineE ends a line, HL at its ; or
; its end: its comment, or its blank,
; and what the next comment line needs.
; Keeps HL.

tsLineE:
  ld a,(TBGC)    ; Comments and blanks
  or a           ; only go in with /C.
  ret z
  push hl
  ld a,(PCTL)    ; A line kept whole is
                 ; written.
  or a
  jr nz,.out
  ld a,(hl)
  cp ';'
  jr z,.cmt
  cp EOFCH       ; Nothing past the last
                 ; line ending.
  jr nz,.eol
  ld de,(LINEP)
  sbc hl,de
  add hl,de
  jr z,.out

.eol:
  ld a,$FF       ; Nothing goes on.
  ld (UNDER),a
  ld a,(LINEF)
  and 1
  jr nz,.code
  ld de,(WEND)   ; A line ended by the
                 ; window's own line
                 ; feed is not the
                 ; text's.
  or a
  sbc hl,de
  jr z,.out
  ld a,(LBLANK)  ; A run of blanks is
                 ; one.
  or a
  jr nz,.out
  dec a
  ld (LBLANK),a
  ld a,16
  call tsHead
  call tsRec
  jr .out

.code:
  xor a
  ld (LBLANK),a

.out:
  pop hl
  ret

.cmt:
  xor a
  ld (LBLANK),a
  ld a,(LINEF)
  and 1
  jr z,.line
  ld hl,(LINEB)  ; A trailing comment:
                 ; one right of the
                 ; code's start goes on
                 ; it.
  call colOf
  ld (UNDER),a
  ld c,$FF
  ld a,15
  pop hl
  jr tsCmt

.line:
  call colOf     ; Does this comment
                 ; line go on the one
                 ; before?
  ld b,a
  ld a,(UNDER)
  cp b           ; Carry: it is right of
                 ; the code.
  ld c,1
  jr c,.write
  dec c
  ld a,$FF
  ld (UNDER),a

.write:
  ld a,14
  pop hl

; tsCmt writes a comment record of kind
; A, with a place byte C unless FFh, its
; text after the ; at HL. Keeps HL.

tsCmt:
  call tsHead
  ld a,c
  inc a
  jr z,.text
  dec a
  call hdByte

.text:
  push hl
  inc hl
  call txtEnd
  call tsText
  pop hl
  ret

; txtEnd gives DE the end of the text at
; HL on its line, less blanks at its
; end. trimR trims blanks back from DE
; to HL. Keeps HL.

txtEnd:
  ld d,h
  ld e,l

.fwd:
  ld a,(de)
  cp LF
  jr z,trimR
  cp CR
  jr z,trimR
  cp EOFCH
  jr z,trimR
  inc de
  jr .fwd

trimR:
  ld a,e
  cp l
  jr nz,.chk
  ld a,d
  cp h
  ret z

.chk:
  dec de
  ld a,(de)
  cp ' '
  jr z,trimR
  cp 9
  jr z,trimR
  inc de
  ret

; tsVerb writes the line at LINEP as it
; is: a %IF, %ELSE or %ENDIF, or a line
; not assembled. Keeps all registers.

tsVerb:
  push af
  ld a,(TBGC)
  or a
  jr z,.ret
  push bc
  push de
  push hl
  ld a,$FF
  ld (PCTL),a
  ld (UNDER),a
  xor a
  ld (LBLANK),a
  ld a,17
  call tsHead
  ld hl,(LINEP)
  push hl
  call skipB     ; A line of % from its
  cp '%'         ; %.
  jr nz,.whole
  ex (sp),hl

.whole:
  pop hl
  call txtEnd
  call tsText
  jp popRet      ; The registers back.

.ret:
  pop af
  ret

; tsPath builds an include's record, HL
; past the closing quote of the path at
; PATHS: the file's number to come, the
; name after any /, and the path with
; comments. Keeps HL.

tsPath:
  ld a,(DEPTH)   ; To see if it is
                 ; opened.
  ld (DEP0),a
  push hl
  call tsClr
  dec hl
  ex de,hl       ; DE: the path's end.

; incName validated the basename at BC.

  xor a          ; The file's number,
                 ; later.
  call fdByte
  ld h,b
  ld l,c
  call fdText
  ld hl,(PATHS)
  ld a,(TBGC)
  or a
  jr nz,.path
  ld h,d         ; No path.
  ld l,e

.path:
  call fdText
  pop hl
  ret

; tsIncQ writes the include's record if
; its file was opened: not one already
; read. Keeps HL.

tsIncQ:
  ld a,(DEPTH)
  ld b,a
  ld a,(DEP0)
  cp b
  ret z

; The file is open: number it.

  push hl
  call fileNo    ; Its place in FSTK.
  ld a,(FILEN)
  ld (hl),a
  ld (FLDBUF),a
  inc a
  ld (FILEN),a
  call tsIncR
  pop hl
  ret

; tsIncR writes a file's start from the
; fields.

tsIncR:
  ld a,12
  call tsHd0
  call tsRec

; tsFresh marks a record that is no
; comment, after which no comment goes
; on.

tsFresh:
  call tsMark
  ld a,$FF
  ld (UNDER),a
  xor a
  ld (LBLANK),a
  ret

; tsFEnd writes the end of the file
; being read. Changes all registers.

tsFEnd:
  ld a,13
  call tsHead
  call fileNo
  call fdByte
  call tsRec
  jr tsFresh

; tsScope counts the scope's privates
; and puts them in the spool in their
; order: the list, newest first, is
; turned round. Changes all registers.

tsScope:
  ld hl,(PBASE)
  ld de,(PNUM)
  add hl,de
  jp c,erFull    ; Keep the cumulative
                 ; count in one word.
  ld (PBASE),hl
  ld hl,0
  ld (PNUM),hl
  ld hl,(PRIVH)
  ld a,h
  or l
  ret z
  ld (PRIVT),hl  ; The head will be the
                 ; tail.
  ld de,0

.turn:
  ld c,(hl)
  inc hl
  ld b,(hl)
  ld (hl),d
  dec hl
  ld (hl),e
  ld d,h
  ld e,l
  ld h,b
  ld l,c
  ld a,h
  or l
  jr nz,.turn
  ld (PRIVH),de
  ex de,hl

.each:
  push hl
  call nmEnt
  ld hl,NMBUF
  ld a,'P'
  call spl16
  pop hl
  call nextHL
  jr nz,.each
  ret

; nmEnt builds at NMBUF the 16 bytes of
; the name record HL: its name, value,
; flags and case. Keeps HL.

nmEnt:
  push hl
  ld de,NMBUF
  ld b,16
  call clrB
  push hl
  ld de,RNAME
  add hl,de
  ld de,NMBUF

.name:
  ld a,(hl)
  inc hl
  ld b,a
  and $7F
  ld (de),a
  inc de
  bit 7,b
  jr z,.name
  pop hl
  inc hl
  inc hl
  ld a,(hl)      ; The value.
  ld (NMBUF+8),a
  inc hl
  ld a,(hl)
  ld (NMBUF+9),a
  inc hl
  ld c,(hl)      ; The flags: bits 7,6
  ld a,c         ; to 3,2; bit 3 to 0;
  rlca           ; bit 0 to 1.
  rlca
  rlca
  rlca
  and $0C
  bit 3,c
  jr z,.lab
  inc a          ; A label.

.lab:
  bit 0,c
  jr z,.dat
  or 2           ; Data.

.dat:
  ld (NMBUF+10),a
  inc hl
  inc hl
  inc hl
  ld a,(hl)      ; The case.
  ld (NMBUF+11),a
  pop hl
  ret
