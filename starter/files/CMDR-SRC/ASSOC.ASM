; Text files, included by cmdr.asm after
; run.asm: the reader that TECOS.EXT,
; TECOS.MNU and CMDRHELP.HLP share, and
; the command TECOS.EXT gives a type.

; Read the text named at HL from CMDR's
; own drive, or from drive A, to TxBuf,
; EXTCAP bytes at most, with 1Ah at its
; end. NC: HL at it. CY: no file or a
; disk error. Past EXTCAP only whole
; lines count. TxFcb leaves the editor's
; Fcb alone.

sysTx:
  ld a,(ExeDrv)

loadTx:
  push hl
  push af
  call user
  pop af
  pop hl
  ld de,TxFcb
  call mkFcb
  ld c,15        ; open
  ld de,TxFcb
  call diskDo
  ret c          ; none, or unread

  ld hl,TxBuf
  ld b,EXTCAP/128

.rec:
  push hl
  push bc
  ex de,hl
  call dmaSet    ; the record here
  ld c,20
  ld de,TxFcb
  call diskDo
  pop bc
  pop hl
  or a
  jr nz,.end     ; the last, or bad
  ld de,128
  add hl,de
  djnz .rec

; A file that fills the room may be
; cut in a line: end the text after
; its last whole one.

  ld bc,EXTCAP
  dec hl
  ld a,LF
  cpdr           ; back to an LF
  jr nz,.whole   ; not one line end
  inc hl

.whole:
  inc hl
  xor a          ; read without error

.end:
  ld (hl),$1A    ; the text's end
  push af
  call dmaDef
  pop af
  add a,1        ; CY: a disk error
  ld hl,TxBuf
  ret

; Find the line in TECOS.EXT for the
; type at (Nm): TYP=command, or
; *=command for any type. NC: HL at the
; command. CY: no file or no line.

assoc:
  ld hl,ExtName
  call sysTx
  ret c

.line:
  ld a,(hl)
  cp $1A
  jr z,.no
  cp '*'
  jr nz,.key
  inc hl         ; any type
  jr .eq

.key:
  ld de,(Nm)
  ld b,3

.ch:
  ld a,(hl)
  cp '='
  jr z,.pad
  call upper
  ex de,hl
  cp (hl)
  ex de,hl
  jr nz,.skip
  inc hl
  inc de
  djnz .ch

.eq:
  ld a,(hl)
  cp '='
  jr z,lead

.skip:
  call nextTx
  jr .line

; The line's type is shorter: the
; file's must end there too.

.pad:
  ld a,(de)
  cp SPACE
  jr z,.eq
  jr .skip

.no:
  scf
  ret

; HL past the next LF, or at the 1Ah.
; Keeps BC and DE.

nextTx:
  ld a,(hl)
  cp $1A
  ret z
  inc hl
  cp LF
  jr nz,nextTx
  ret

; HL at a =, moved on to the command
; past any blanks. NC.

lead:
  inc hl
  ld a,(hl)
  cp SPACE
  jr z,lead
  cp TAB
  jr z,lead
  or a
  ret
