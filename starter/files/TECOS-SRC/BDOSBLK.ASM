; BDOS block mapping: an FCB's block
; numbers, allocation, zero fill, disk
; positions and the next extent.

; Return DE = SEQREC's allocation block
; in PARAM's FCB extent or 0 for none.
; DSM<256 uses one-byte map cells,
; otherwise two. HL points to the cell's
; last byte. IX = DPB.
; Clobbers A, BC and F.

FCBLOCK:
  call FCBADDR   ; map cell address
  ld e,(hl)      ; the block's low byte
  ld d,0
  ld ix,(DPBPTR)
  ld a,(ix+6)    ; DSM's high byte
  or a
  ret z          ; one-byte map cell
  inc hl
  ld d,(hl)      ; high byte of block
  ret

; Return HL at PARAM FCB byte 32, CR.
; Clobbers DE and carry.

FCBCR:
  ld de,32       ; CR offset
  jr FCBOFF

; Return HL at PARAM FCB byte 12, EX.
; Clobbers DE and carry.

FCBEX:
  ld de,12       ; EX offset

; Return HL at offset DE in PARAM's FCB.
; Keeps A, BC and DE. Carry changes.

FCBOFF:
  ld hl,(PARAM)  ; program FCB address
  add hl,de
  ret

; Return HL at SEQREC's allocation-map
; cell in PARAM's FCB. Block index =
; ((EX AND EXM)*128 + SEQREC) >> BSH.
; Requires BSH>=1. Clobbers A, BC, DE
; and F.

FCBADDR:

; DPB offsets: BSH=2, EXM=4.

  ld hl,(DPBPTR)
  inc hl
  inc hl
  ld b,(hl)      ; BSH
  inc hl
  inc hl
  ld c,(hl)      ; EXM
  call FCBEX
  ld a,(hl)
  and c          ; extent within entry
  ld h,a
  ld a,(SEQREC)
  add a,a
  ld l,a         ; twice record index
  srl h          ; extent*128 + SEQREC
  rr l

RECSHFT:
  srl h          ; divide by block size
  rr l
  djnz RECSHFT
  ld a,l         ; block index in map

  ld c,a
  ld hl,(DPBPTR)
  ld de,6
  add hl,de
  ld a,(hl)      ; DSM's high byte
  or a
  ld a,c
  jr z,BLOCKBYT  ; one-byte cell offset
  add a,a        ; two-byte cell offset

BLOCKBYT:
  ld e,a
  ld d,0
  ld hl,(PARAM)
  ld bc,16       ; FCB map offset 16
  add hl,bc
  add hl,de      ; HL at the cell
  ret

; Allocate the first free block from the
; BIOS-provided allocation vector.
; Publish it in PARAM's FCB map cell for
; SEQREC and mark DPH byte 4 changed.
; Returns A=0, DE=block, IX=DPB. A=2: no
; free block. Clobbers BC, HL and F.

ALLOCBLK:

; Allocation vector: bit 7 of its first
; byte represents block 0.

  ld hl,(ALVPTR)

  ld ix,(DPBPTR)
  ld de,0        ; block represented
  ld c,$80       ; bit for block DE

ALLOCLOP:
  ld a,(hl)
  and c
  jr z,ALFOUND   ; clear bit: free block
  ld a,d
  cp (ix+6)
  jr nz,ALNEXT   ; below DSM
  ld a,e
  cp (ix+5)
  jr z,ALFULL    ; DSM already in use

ALNEXT:
  inc de         ; the next block
  srl c

  jr nz,ALLOCLOP
  inc hl
  ld c,$80       ; next byte, bit 7
  jr ALLOCLOP

; Publish allocated block DE in the FCB
; map and clear S2 bit 7 immediately.
; Mark its allocation bit and DPH byte 4
; changed. A later close must publish
; this allocation even if the record
; write fails. Returns A=0.

ALFOUND:
  ld a,(hl)
  or c           ; the block now in use
  ld (hl),a

  ld hl,(DPHPTR) ; DPH base for byte 4
  inc hl
  inc hl
  inc hl
  inc hl
  ld (hl),1      ; allocation changed
  push de        ; save block number
  ld de,14       ; S2 dirty bit
  call FCBOFF    ; FCB map changed
  res 7,(hl)
  call FCBADDR   ; record map cell
  pop de
  ld (hl),e      ; the block's low byte
  ld a,(ix+6)
  or a
  jr z,ALLOCDON  ; one-byte map cell
  inc hl
  ld (hl),d      ; block high byte

ALLOCDON:
  xor a          ; 0: a block claimed
  ret

; All blocks through DSM are in use.
; Return A=2.

ALFULL:
  ld a,2         ; 2: no block free
  ret

; Zero each record of a new block for
; function 40 before the target write.
; Takes DE = block, SEQREC = target.
; Zeroes the 128-byte directory buffer
; addressed by DIRPTR. Each write uses
; it as BIOS DMA. DMABACK restores BIOS
; DMA to the address in CURDMA before
; testing the result. Errors take
; BADSECT under ERRMODE, set by function
; 45. Error handling does not resume
; here.
; Success restores DE and SEQREC.
; Clobbers AF, BC, HL, IX, TARGEX,
; ALLEFT, ZEROBN, IOTRK and IOSEC.

ZEROBLK:

  ld (ZEROBN),de
  ld a,(SEQREC)
  ld (TARGEX),a  ; save target record
  ld hl,(DIRPTR)
  ld (hl),0      ; zero first byte
  ld d,h
  ld e,l
  inc de         ; replicate zero byte
  ld bc,127
  ldir           ; 128 zero bytes
  ld ix,(DPBPTR)
  ld a,(ix+3)    ; BLM: records minus 1
  inc a
  ld (ALLEFT),a  ; records left to zero
  dec a
  cpl            ; mask block start
  ld b,a
  ld a,(SEQREC)
  and b          ; first record in block
  ld (SEQREC),a

ZEROLOOP:
  ld de,(ZEROBN)
  call POSREC    ; position zero record
  ld bc,(DIRPTR)
  call BIODMA    ; DMA at zero buffer
  ld c,2         ; type 2: new block
  call BIOWRS
  call DMABACK   ; restore DMA, test I/O
  ld hl,SEQREC
  inc (hl)       ; next record
  ld hl,ALLEFT
  dec (hl)       ; records left
  jr nz,ZEROLOOP
  ld a,(TARGEX)
  ld (SEQREC),a  ; restore target record

; Restore the input block number.

  ld de,(ZEROBN)
  ret

; Position the BIOS at SEQREC within
; allocation block DE. Validate DE<=DSM
; before the 16-bit block shift. Invalid
; blocks take BADSECT. BSH, BLM and SPT
; are read through IX, which CHKBLK
; leaves at the DPB.
; Divide the data-relative record by
; SPT. Add OFF to the quotient, then
; SEEKP selects IOTRK and translates
; IOSEC, the remainder, through XLT.
; Clobbers A, BC, DE, HL, IX and F.

POSREC:
  call CHKBLK    ; reject block past DSM
  ex de,hl       ; HL = the block
  ld a,(ix+2)    ; BSH: CHKBLK set IX
  or a
  jr z,BLOCKSCA  ; BSH 0: no shift
  ld b,a

BLOCKSHF:
  add hl,hl      ; block to first record
  djnz BLOCKSHF  ; one shift per BSH bit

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
; it through EXOPEN. EX wraps after 31.
; On wrap, increment the six-bit S2
; module while preserving bit 7.
; Returns as NEXTFIND, with EXBACK armed
; and the old EX/S2 in TARGEX/TARGS2.
; Clobbers every register.

NEXTEXT:
  call FCBEX
  ld a,(hl)
  inc a
  and $1F        ; wrap EX at 32
  ld (TARGEX),a
  inc hl
  inc hl
  ld a,(hl)      ; S2

; No EX wrap: S2 unchanged. Z is still
; the AND's.

  jr nz,NEXTS2
  ld b,a
  and $3F
  inc a
  and $3F        ; module modulo 64
  ld c,a
  ld a,b
  and $80        ; with S2's bit 7 kept
  or c

NEXTS2:
  ld (TARGS2),a  ; the next EX/S2

; Swap TARGEX/TARGS2 into PARAM's FCB,
; keeping its old EX/S2 there, and arm
; EXBACK. Until the caller settles the
; extent, a BDOS error restores the old
; EX/S2 to match the FCB's RC and map
;. Open as NEXTFIND.

EXOPEN:
  call EXSWAP    ; target in, old kept
  ld a,1
  ld (EXBACK),a  ; armed for BDERR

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