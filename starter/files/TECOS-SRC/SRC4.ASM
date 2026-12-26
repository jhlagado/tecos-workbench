SCROPEN:
  ld (SORG),a
  ld de,SFCB
  ld bc,12
  ldir           ; drive, name, type
  or a
  jr z,.ready    ; typed script
  call sysDrv
  ld (SFCB),a
.ready:
  xor a

; Clear the FCB tail and SOPEN through
; SEOF. Start at record and offset zero
; with no record buffered.

  ld b,SORG-SFCB-12

SCRO1:
  ld (de),a      ; the rest clear
  inc de
  djnz SCRO1
  ld de,SFCB
  ld c,15        ; 15: open
  call BDOS
  inc a          ; FFh: no file
  scf
  ret z
  ld (SOPEN),a   ; open
  or a           ; successful open
  ret

; The script's next line, zero-ended,
; into the 128 bytes at DE: at most 127
; characters, the rest of a longer line
; read past. CR, LF and CR LF each end
; a line; empty lines and lines that
; start with ; are passed over. NC: A
; is the script's origin. Carry: no
; script, or its end, which closes it.
; The record is read again at each line,
; since commands and programs use
; LOADBUF and the DMA between lines.
; Changes all.

SCRLINE:
  ld a,(SOPEN)
  or a
  scf
  ret z          ; no script
  ld (SLBEG),de

SCRL0:
  xor a
  ld (SLOAD),a   ; the record again
  ld de,(SLBEG)
  ld b,127       ; slots left

SCRL1:
  call SCRGET    ; the next byte
  jr c,SCREOF    ; the script's end
  cp 13
  jr z,SCREOL    ; CR ends a line
  cp 10
  jr z,SCREOL    ; LF ends a line
  inc b          ; full? A kept
  dec b
  jr z,SCRL1     ; full: read past
  ld (de),a
  inc de
  dec b
  jr SCRL1

SCREOL:
  call SCRMT
  jr z,SCRL1     ; nothing yet

SCRDONE:
  xor a
  ld (de),a      ; zero-ended
  ld hl,(SLBEG)
  ld a,(hl)
  xor ';'        ; NC
  jr z,SCRL0     ; a comment
  ld a,(SORG)    ; the origin, NC
  ret

SCREOF:
  call SCRMT
  jr nz,SCRDONE  ; a last, unended line
  xor a
  ld (SOPEN),a   ; closed
  scf
  ret

; Z if no byte is stored: DE is SLBEG.

SCRMT:
  ld hl,(SLBEG)
  or a
  sbc hl,de
  ret

; The script's next byte in A, NC.
; Zero, 1Ah or the end of its last
; record: carry, now and at every later
; call. A read's BDOS error closes the
; script. Keeps BC and DE.

SCRGET:
  ld a,(SEOF)
  or a
  scf
  ret nz         ; ended before
  ld hl,SOFF
  ld a,(hl)
  cp 128
  jr nz,SCRG1    ; within the record
  ld (hl),0      ; the next record
  xor a
  ld (SLOAD),a
  ld hl,(SFCB+33)
  inc hl
  ld (SFCB+33),hl

SCRG1:
  ld a,(SLOAD)
  or a
  jr nz,SCRG2    ; it is there
  push bc
  push de
  xor a          ; closed while read: a
  ld (SOPEN),a   ; BDOS error's warm
  call SETLB     ; boot ends it
  ld de,SFCB
  ld c,33        ; 33: read by number
  call BDOS
  ld hl,DEFDMA   ; the DMA back
  ld (CURDMA),hl
  pop de
  pop bc
  or a
  jr nz,SCREND   ; past its last record
  inc a
  ld (SLOAD),a
  ld (SOPEN),a   ; open again

SCRG2:
  ld hl,SOFF
  ld a,(hl)
  inc (hl)       ; the next byte's
  ld hl,LOADBUF
  add a,l
  ld l,a
  jr nc,SCRG3
  inc h

SCRG3:
  ld a,(hl)
  or a
  jr z,SCREND    ; zero ends it
  cp 26
  jr z,SCREND    ; 1Ah ends it
  or a           ; a byte, NC
  ret

SCREND:
  ld a,1
  ld (SEOF),a    ; ended
  scf
  ret


; Wait for a key without echo. PAUSE
; and the console pager both use it.
ReadKey6:
  ld e,$FF
  ld c,6
  call BDOS
  or a
  jr z,ReadKey6
  ret
