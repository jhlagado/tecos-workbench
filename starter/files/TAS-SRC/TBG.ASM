; The program file, version 4, described
; in docs/tbg4.md: the statements as TAS
; reads them, then the privates and the
; index from a spool file, then the
; names and labels, then the
; header. Comments go in only with /C on
; the command line.

; tbgArgs looks for /C in the command
; tail, before the first record
; overwrites it. Changes A, B and HL.

tbgArgs:
  ld hl,DEFDMA   ; The tail's length.
  ld b,(hl)
  inc b

.next:
  dec b          ; Past the tail: no /C.
  ret z
  inc hl
  ld a,(hl)
  cp '/'
  jr nz,.next
  inc hl         ; The letter after it.
  ld a,(hl)
  dec hl
  and $DF        ; Either case.
  cp 'C'
  jr nz,.next
  ld a,$FF       ; Comments go in.
  ld (TBGC),a
  ret

; fcb2Q answers Z when the command names
; no output: its second name is blank,
; or is the option.

fcb2Q:
  ld a,(FCB2+1)
  cp '/'
  ret z
  cp ' '
  ret

; tbgOpen makes the spool NAME.$$S
; beside the work file, and starts the
; statements with the source's own
; record. Called after dbgOpen. Keeps
; HL.

tbgOpen:
  push hl
  ld hl,DBGFCB   ; The work file's drive
                 ; and name.
  ld de,SPLFCB
  ld bc,TxtSpl
  call namTyp
  call splNew
  ld hl,SPLBUF   ; An empty buffer.
  ld (SPLP),hl
  ld a,32        ; A checkpoint at the
                 ; first statement.
  ld (SINCE),a
  ld a,$FF       ; No comment goes on.
  ld (UNDER),a
  ld hl,HDBUF
  ld (HDP),hl
  ld a,1         ; The source is file 0.
  ld (FILEN),a

; Its name, from its FCB.

  ld hl,FLDBUF+2
  ld de,FRAMES+1
  call fcbName
  ld (FLDP),hl
  ld de,FLDBUF+2
  or a
  sbc hl,de
  ld a,l         ; The name's count.
  ld (FLDBUF+1),a
  xor a          ; File 0.
  ld (FLDBUF),a
  call fdByte    ; No path.
  call tsIncR
  pop hl
  ret

; Format the FCB at DE into HL for the
; file record and console. The root
; always has a type. Includes may not.

fcbName:
  ld b,8
  call .part
  ld a,(de)
  cp ' '
  ret z
  ld (hl),'.'
  inc hl
  ld b,3

.part:
  ld a,(de)
  inc de
  and $7F
  cp ' '
  jr z,.skip
  ld (hl),a
  inc hl

.skip:
  djnz .part
  ret

TxtSpl:
  DB "$$S"

; splNew deletes any old spool and makes
; it afresh.

splNew:
  ld de,SPLFCB
  ld c,FBDEL
  call BDOS
  call splClr
  ld de,SPLFCB
  ld c,FBMAKE
  jp bdosOk      ; FFh: the directory
                 ; is full.

; splClr zeros the spool FCB past its
; name, for a fresh open.

splClr:
  ld de,SPLFCB+12   ; Past the name.
  jp clr24

; splWord adds the word HL to the spool,
; splPut A. Both keep all registers but
; A and the flags. SPLBUF starts a page,
; so bit 7 of the place marks it full.

splWord:
  ld a,l
  call splPut
  ld a,h

splPut:
  push hl
  ld hl,(SPLP)
  ld (hl),a
  inc l          ; Minus: 128 bytes
                 ; held.
  ld (SPLP),hl
  pop hl
  ret p
  push hl
  push de
  push bc
  xor a          ; Back to the start.
  ld (SPLP),a
  call splWr
  pop bc
  pop de
  pop hl
  ret

; splWr writes the spool's buffer; splIO
; does BDOS function C on it.

splWr:
  ld c,FBWRITE
  call splIO
  jp okStat      ; The disk may be full.

splIO:
  push bc
  ld de,SPLBUF
  call dma       ; Records pass through
                 ; SPLBUF.
  pop bc
  ld de,SPLFCB
  jp wBdos

; spl16 adds the tag in A, then 16 bytes
; from HL, to the spool. Keeps DE and
; BC.

spl16:
  call splPut
  push bc
  ld b,16

.byte:
  ld a,(hl)
  call splPut
  inc hl
  djnz .byte
  pop bc
  ret

; hdByte adds A to the record's head;
; hdWord adds HL. Both keep all
; registers but A.

hdWord:
  ld a,l
  call hdByte
  ld a,h

hdByte:
  push hl
  ld hl,(HDP)
  ld (hl),a
  inc hl
  ld (HDP),hl
  pop hl
  ret

; hdCount adds the count HL to the head:
; a byte, or 255 and a word.

hdCount:
  ld a,h
  or a
  jr nz,.big
  ld a,l
  cp 255
  jr nz,hdByte

.big:
  ld a,255
  call hdByte
  jr hdWord

; fdByte adds A to the record's fields;
; fdWord adds HL. Both keep all
; registers but A.

fdWord:
  ld a,l
  call fdByte
  ld a,h

fdByte:
  push hl
  ld hl,(FLDP)

; Reject an overlong statement before
; it can reach the spool FCB. Inserting
; a long count can advance HL by two
; more bytes between calls.

  ex af,af'
  ld a,l
  sub LOW(FLDLIM)
  ld a,h
  sbc a,HIGH(FLDLIM)
  jp nc,erLine
  ex af,af'
  ld (hl),a
  inc hl
  ld (FLDP),hl
  pop hl
  ret

; fdText adds the text from HL to DE,
; less than 255 bytes, to the fields
; with its count. Changes A, B and HL.

fdText:
  push de
  ex de,hl
  or a
  sbc hl,de      ; L: its length.
  ld a,l
  ld b,l
  call fdByte
  ex de,hl       ; HL at the text.
  pop de
  inc b
  jr .next

.char:
  ld a,(hl)
  call fdByte
  inc hl

.next:
  djnz .char
  ret

; tsText ends the record with the text
; from HL to DE, at most 240 bytes; the
; rest goes in records of its own, each
; as long. Changes all registers.

tsText:
  push de        ; The text's end.

.part:
  pop de
  push de
  ex de,hl
  or a
  sbc hl,de      ; HL: what is left.
  ld bc,241
  sbc hl,bc
  jr c,.last
  ld hl,240
  add hl,de
  ex de,hl
  call fdText    ; HL past the part.
  push hl
  call tsRec
  ld a,18        ; The text goes on.
  call tsHd0
  pop hl
  jr .part

.last:
  ex de,hl
  pop de
  call fdText    ; Into tsRec, which
                 ; follows.

; tsRec writes a record, its length then
; the head from HDBUF and the fields
; from FLDBUF; then both are empty.
; Changes all registers.

tsRec:
  ld a,(HDP)
  sub LOW(HDBUF)
  ld c,a         ; BC counts the head.
  ld b,0
  ld hl,(FLDP)
  ld de,FLDBUF
  or a
  sbc hl,de
  push hl        ; Field count.
  add hl,bc
  inc hl         ; Include the length.
  ld a,h
  or a
  jr nz,.long
  ld a,l
  call dbgPut
  jr .count

.long:
  xor a          ; Zero and a word.
  call dbgPut
  inc hl
  inc hl
  call dbgWord

.count:
  ld de,(TPOS)   ; Count the whole
  add hl,de      ; record once.
  ld (TPOS),hl
  jr nc,.head
  ld hl,TPOS+2
  inc (hl)

.head:
  ld hl,HDBUF
  call dbgBlk
  pop bc
  ld hl,FLDBUF
  call dbgBlk
  jp tsClr

; tsMark notes that the next line's
; records start here, after a record
; that is no comment.

tsMark:
  ld hl,TPOS
  ld de,LSTART
  jp mv3         ; Three bytes.

; tsLine0 starts a line, HL at its first
; character past blanks. Keeps all
; registers.

tsLine0:
  push af
  ld (LINEB),hl
  xor a
  ld (LINEF),a
  ld (PCTL),a
  pop af

; tsNext starts a statement, on a line
; or after \. Keeps all registers.

tsNext:
  push hl
  push de
  call here      ; The address it starts
                 ; at.
  ld (STA),de
  ld hl,FLDBUF
  ld (FLDP),hl
  pop de
  pop hl
  ret

; tsName notes the line's first name,
; which a label or equate defines. Keeps
; all registers.

tsName:
  push hl
  ld hl,(NAMEAT)
  ld (DEFSP),hl
  pop hl
  ret

; Carry selects directive A. A label
; before executable code stands alone.
; Preserve AF, DE and HL.

tsOp:
  push af
  push de
  push hl
  jr c,.dir
  xor a          ; An instruction.
  jr .kind

.dir:
  ld e,a
  ld d,0
  ld hl,DKIND
  add hl,de
  ld a,(hl)

.kind:
  ld (STKIND),a
  dec a          ; DB to DS are data,
                 ; kinds 1 to 6.
  cp 6
  call nc,tsLabR
  pop hl
  pop de
  pop af
  ret

; The statement kind of each directive,
; by its number in DIRTAB.

DKIND:
  DB 0,8,1,2,6,7,3,4,5,0,9,19

; tsEqu takes an equate. Keeps all
; registers.

tsEqu:
  push af
  ld a,10
  ld (STKIND),a
  pop af
  ret

; tsLabR writes the label the line
; defines, if it does, as a record of
; its own. Changes A, BC, DE.

tsLabR:
  push hl
  ld hl,(DEFR)
  ld a,h
  or l
  jr z,.out
  ld a,(STKIND)
  push af
  ld a,11
  ld (STKIND),a
  call tsEnd0
  pop af
  ld (STKIND),a

.out:
  pop hl
  ret

; colOf gives A the column of HL on its
; line, tabs taken to multiples of
; eight, at most 255. Keeps all
; registers but A.

colOf:
  push hl
  push de
  push bc
  ex de,hl
  ld hl,(LINEP)
  ld c,0

.next:
  ld a,l
  cp e
  jr nz,.go
  ld a,h
  cp d
  jr z,.done

.go:
  ld a,(hl)
  inc hl
  cp 9
  jr nz,.one
  ld a,c
  or 7
  ld c,a

.one:
  inc c
  jr nz,.next
  dec c          ; 255 at most.
  jr .next

.done:
  ld a,c
  pop bc
  pop de
  pop hl
  ret

; tsDef notes HL the record a label or
; equate defines. Keeps all registers.

tsDef:
  ld (DEFR),hl
  ret

; tsLabel ends a line that is a label
; alone. Keeps HL.

tsLabel:
  ld a,11
  ld (STKIND),a

; tsEnd writes the statement's record.
; Keeps HL.

tsEnd:
  push hl
  call tsEnd0
  pop hl
  ret

; tsEnd0 writes it. Changes all
; registers.

tsEnd0:
  call staOff    ; HL is the offset from
                 ; the start.
  push hl        ; Its bytes.
  call tsChk
  ld a,(STKIND)
  ld c,a         ; C is the kind.
  ld de,(DEFR)   ; DE is the record.
  ld a,d
  or e
  ld a,c
  jr z,.nodef
  or $20         ; It defines a name.

.nodef:
  call hdByte
  pop hl
  ld a,c         ; A label's record
                 ; places nothing.
  cp 11
  jr z,.empty
  ld a,(BSSON)   ; RAM has no bytes
  or a           ; in the image.
  jr z,.count

.empty:
  ld hl,0

.count:
  call hdCount
  ex de,hl
  ld a,h
  or l
  jr z,.emit
  ld de,(DEFSP)  ; The reference, to the
  call refOf     ; head.
  push af
  ld h,b
  ld l,c
  call hdWord
  pop af
  call nz,hdByte
  ld a,(STKIND)  ; An equate has no
                 ; scope.
  cp 10
  jr z,.emit
  res 6,b        ; Drop use-site case.
  ld hl,(PBASE)
  bit 7,b
  jr z,.global
  add hl,bc      ; Absolute private ID.
  jp c,erFull
  jr .label

.global:
  call hdWord    ; The new scope.
  ld h,b
  ld l,c

.label:
  ld a,'L'       ; Address and name ID.
  call splPut
  ex de,hl
  ld hl,(STA)
  call splWord
  ex de,hl
  call splWord
  ld hl,(NLAB)
  inc hl
  ld (NLAB),hl

.emit:
  call tsRec
  call tsMark
  ld hl,(STNUM)
  inc hl
  ld (STNUM),hl
  ld hl,SINCE
  inc (hl)
  ld hl,LINEF
  set 0,(hl)
  ld hl,0
  ld (DEFR),hl
  ret
