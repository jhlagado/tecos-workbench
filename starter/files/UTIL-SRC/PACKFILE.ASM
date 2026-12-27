; Read files for ZIP. Every record goes
; in whole, since CP/M keeps no byte
; count.

; Build four pages of CRC-32 results,
; lowest byte first, for each index C.
makeCrc:
  ld c,0
.entry:
  ld de,0
  ld h,d
  ld l,c
  ld b,8
.bit:
  srl d
  rr e
  rr h
  rr l
  jr nc,.next
  ld a,d
  xor $ED
  ld d,a
  ld a,e
  xor $B8
  ld e,a
  ld a,h
  xor $83
  ld h,a
  ld a,l
  xor $20
  ld l,a
.next:
  djnz .bit
  ld b,CRC_PAGE
  ld a,l
  ld (bc),a
  inc b
  ld a,h
  ld (bc),a
  inc b
  ld a,e
  ld (bc),a
  inc b
  ld a,d
  ld (bc),a
  inc c
  jr nz,.entry
  ret

; Set File to its first record. Return
; the length HL in records.
measure:
  ld hl,File+12
  ld b,24
  xor a
.zero:
  ld (hl),a
  inc hl
  djnz .zero
  ld de,File
  ld c,35
  call lookup    ; A is always FFh
  ld a,(File+35)
  or a
  ld hl,Large
  jp nz,error
  ld hl,(File+33)
  ret

; Pack one file: CRC pass, local header,
; then its data. The CRC comes first so
; that the header can hold it.
pack:
  ld hl,$FFFF
  ld (Crc),hl
  ld (Crc+2),hl
  ld hl,sum
  call records
  ld hl,Crc
  ld b,4
.flip:
  ld a,(hl)
  cpl
  ld (hl),a
  inc hl
  djnz .flip

  ; Size is the records times 128.
  ld hl,(File+33)
  xor a
  srl h
  rr l
  rra
  ld (Size),a
  ld (Size+1),hl
  ld (Packed),a
  ld (Packed+1),hl

  ; Keep CRC, size and position.
  ld hl,(Entry)
  ld de,11
  add hl,de
  ex de,hl
  ld hl,Crc
  ld bc,4
  ldir
  ld hl,Size
  ld c,3
  ldir
  ld hl,Pos
  ld c,3
  ldir

  ld de,LocalSig
  ld a,4
  call put
  ld de,Head+6
  ld a,26
  call put
  call putName
  ld hl,putRec

; Read File from the start, calling HL
; with each record at Data.
records:
  ld (Work),hl
  call measure
  ld (Left),hl
  ld de,File
  ld c,15
  call lookup
  jr z,gap       ; no first extent
.next:
  ld hl,(Left)
  ld a,h
  or l
  ret z
  dec hl
  ld (Left),hl
  call poll
  ld de,Data
  call dma
  ld de,File
  ld c,20
  call BDOS
  or a
  jr nz,.fail
  ld hl,(Work)
  call jump
  jr .next
.fail:
  dec a
  jp nz,diskErr

; The file ends before its size, so a
; block was never written.
gap:
  ld hl,Gaps
  jp error

; Add the record to the CRC, held in
; DE:BC with C lowest. A' counts bytes.
sum:
  ld hl,Data
  ld bc,(Crc)
  ld de,(Crc+2)
  ld a,128
.byte:
  ex af,af'
  ld a,(hl)
  inc hl
  push hl
  xor c
  ld l,a
  ld h,CRC_PAGE
  ld a,(hl)
  xor b
  ld c,a
  inc h
  ld a,(hl)
  xor e
  ld b,a
  inc h
  ld a,(hl)
  xor d
  ld e,a
  inc h
  ld d,(hl)
  pop hl
  ex af,af'
  dec a
  jr nz,.byte
  ld (Crc),bc
  ld (Crc+2),de
  ret
