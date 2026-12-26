BLOCKSCA:
  ld a,(SEQREC)
  and (ix+3)     ; BLM: record in block
  ld e,a
  ld d,0
  add hl,de      ; data-relative record
  ld e,(ix+0)
  ld d,(ix+1)    ; SPT: records/track
  call DIV16     ; DE track, HL sector
  ld (IOSEC),hl  ; untranslated sector
  ex de,hl
  ld e,(ix+13)
  ld d,(ix+14)   ; OFF: reserved tracks
  add hl,de      ; the track on the disk
  ld (IOTRK),hl

  ld hl,IOTRK    ; IOSEC follows
  jp SEEKP       ; track, XLT sector

; Unsigned HL / DE: quotient in DE,
; remainder in HL. Requires 1<=DE<=8000h
; so the shifted remainder fits 16 bits.
; Before each shift HL<DE.
; A:C shifts out dividend bits and
; shifts in quotient bits one trial
; subtraction later. Returns A=D.
; Clobbers F and BC.

DIV16:
  ld a,h
  ld c,l         ; A:C = the dividend
  ld hl,0        ; initial remainder
  ld b,16        ; one pass for each bit

DIV16L:
  rl c           ; previous quotient bit
  rla            ; next bit to carry
  adc hl,hl      ; append dividend bit
  sbc hl,de      ; carry clear from ADC
  jr nc,DIV16S   ; no borrow: quotient1
  add hl,de      ; restore remainder

DIV16S:
  ccf            ; quotient bit in carry
  djnz DIV16L
  rl c           ; final quotient bit
  rla
  ld d,a
  ld e,c         ; DE = the quotient
  ret

; Advance PARAM's FCB extent and open
; it. EX wraps after 31. On wrap,
; increment the six-bit S2 module while
; preserving bit 7.
; Returns A=0 with matched entry fields
; copied into the FCB or A=1 if absent.
; Clobbers every register.

NEXTEXT:
  call FCBEX
  ld a,(hl)
  inc a
  and $1F        ; wrap EX at 32
  ld (hl),a

; No EX wrap: leave S2 unchanged.

  jr nz,NEXTFIND
  inc hl
  inc hl
  ld a,(hl)      ; S2
  ld b,a
  and $3F
  inc a
  and $3F        ; module modulo 64
  ld c,a
  ld a,b
  and $80        ; with S2's bit 7 kept
  or c
  ld (hl),a

; Open PARAM's FCB extent as EX/S2
; stand. Search in OPENMOD=1 and copy a
; matching directory entry into the FCB.
; Returns A=0 found or A=1 absent.
; Clobbers every register.

NEXTFIND:
  ld a,1         ; mode 1: open into FCB
  call SRCHA     ; first directory entry
  call FINDENT
  add a,1        ; FFh: carry
  ld a,0
  adc a,a        ; 0 open, 1 not found
  ret
