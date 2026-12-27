; Byte positions fit in three bytes.
; BDOS file sizes are in records.
; Work backwards up to 65535 comment
; bytes, 22 header and 127 padding.
zipDir:
  ld hl,(Records)
  ld bc,514
.scan:
  ld a,h
  or l
  jr z,.none
  dec hl
  push bc
  push hl
  ld (Source+33),hl
  call fetch
  ld hl,Buffer+127
  ld b,128
.seek:
  ld a,(hl)
  cp 'P'
  jr nz,.prev
  push hl
  push bc
  ld a,b
  dec a
  ld hl,(Source+33)
  srl h
  rr l
  jr nc,.low
  or 128
.low:
  ld (EndPos),a
  ld (EndPos+1),hl
  call tryEnd
  pop bc
  pop hl
  jr nc,.prev
  pop hl
  pop bc
  ret
.prev:
  dec hl
  djnz .seek
  pop hl
  pop bc
  dec bc
  ld a,b
  or c
  jr nz,.scan
.none:
  ld hl,(Reason)
  jp error

; Test signatures without disturbing
; the reverse scan on a false match.
tryEnd:
  ld (Trial),sp
  ld hl,EndPos
  call seek
  ld hl,(Records)
  dec hl
  ld de,(Source+33)
  or a
  sbc hl,de
  jr nz,.test
  ld a,(Index)
  and 127
  cp 107
  jp nc,.miss
.test:
  ld hl,Local
  ld b,22
  call take
  ld hl,(Local+1)
  ld de,$054B
  or a
  sbc hl,de
  jp nz,.miss
  ld a,(Local+3)
  cp 6
  jp nz,.miss
  ld de,(Local+20)
  call addPos
  ; End must round up to file size.
  ld hl,Pos
  call record
  or a
  jr z,.exact
  inc hl
.exact:
  ld de,(Records)
  or a
  sbc hl,de
  jr nz,.miss
  ld hl,(Local+4)
  ld de,(Local+6)
  ld a,h
  or l
  or d
  or e
  jr nz,.split
  ld hl,(Local+10)
  ld (Count),hl
  ld de,(Local+8)
  inc hl
  ld a,h
  or l
  jr z,.wide
  inc de
  ld a,d
  or e
  jr z,.wide
  sbc hl,de
  jr nz,.split
  ld hl,Local+15
  call highByte
  ld hl,Local+19
  call highByte
  ld hl,Local+16
  ld de,Central
  call copy3
  ld hl,Central
  call seek
  ld de,(Local+12)
  call addPos
  ld hl,Pos+2
  ld a,(Local+14)
  add a,(hl)
  jp c,broken
  ld (hl),a
  call checkEnd
  ; Check count and record boundaries
  ; before accepting a signature.
  call walk
  xor a
  ld (Trial+1),a
  scf
  ret
.split:
  ld hl,Multi
  jr .note
.wide:
  ld hl,Wide
.note:
  ld (Reason),hl
.miss:
retryEnd:
  ld sp,(Trial)
  xor a
  ld (Trial+1),a
  ld hl,EndPos
  call seek
  jp fetch

split:
  ld hl,Multi
  jp error

; HL points to the high byte of a
; four-byte size or offset. Only the
; all-ones sentinel requires ZIP64.
highByte:
  ld a,(hl)
  or a
  ret z
  ld b,3
.more:
  dec hl
  and (hl)
  djnz .more
  inc a
  jp nz,tooBig
  ld hl,Wide
  ld (Reason),hl
  jp badZip

checkEnd:
  ld hl,EndPos
  ld de,Pos
  ld b,3
same:
  ld a,(de)
  cp (hl)
  jp nz,broken
  inc hl
  inc de
  djnz same
  ret

walk:
  ld hl,(Count)
  ld (Entries),hl
  ld hl,Central
  ld de,NextPos
  call copy3
.more:
  ld hl,NextPos
  call seek
  ld hl,(Entries)
  ld a,h
  or l
  jp z,checkEnd
  dec hl
  ld (Entries),hl
  ld hl,Header
  ld b,46
  call take
  ld hl,(Header)
  ld de,$4B50
  or a
  sbc hl,de
  jp nz,broken
  ld hl,(Header+2)
  ld de,$0201
  sbc hl,de
  jp nz,broken
  ld de,(Header+28)
  ld a,(Trial+1)
  or a
  jr z,.read
  call addPos
  call skipAux
  jr .more
.read:
  ex de,hl
  ld a,h
  or a
  jr z,.short
  ld b,20
  ld hl,Path
  call take
  ld hl,Path
  call title
  jp pathErr
.short:
  or l
  jp z,broken
  ld b,l
  ld hl,Path
  call take
  ld (hl),0
  ld hl,Path
  call title
  call skipAux
  call classify
  jr c,.moreSkip
  ld hl,(Header+34)
  ld a,h
  or l
  jp nz,split
  ld a,(Header+8)
  and $41
  ld hl,Crypt
  jp nz,error
  ld hl,(Header+10)
  ld a,h
  or a
  jr nz,badCodec
  ld a,l
  or a
  jr z,.method
  cp 8
  jr nz,badCodec
.method:
  ld hl,Header+23
  call highByte
  ld hl,Header+27
  call highByte
  ld hl,Header+45
  call highByte
  call payload
  call filename
  ld a,(Writing)
  or a
  jr nz,.write
  call reserve
.moreSkip:
  jp .more
.write:
  call extract
  jp .more

badCodec:
  ld hl,Method
  jp error

; No extension is needed for 32-bit
; fields. Skip opaque extra data.
skipAux:
  ld de,(Header+30)
  call addPos
  ld de,(Header+32)
  call addPos
  ld hl,Pos
  ld de,NextPos
  jp copy3

; Central sizes delimit the payload,
; including when bit 3 announces a
; descriptor after the last byte.
payload:
  ld hl,Header+42
  call seek
  ld hl,Local
  ld b,30
  call take
  ld hl,(Local)
  ld de,$4B50
  or a
  sbc hl,de
  jp nz,broken
  ld hl,(Local+2)
  ld de,$0403
  sbc hl,de
  jp nz,broken
  ld hl,Local+6
  ld de,Header+8
  ld b,4
  call same
  ld hl,(Local+26)
  ld de,(Header+28)
  or a
  sbc hl,de
  jp nz,broken
  ld b,e
  ld hl,Path
.name:
  call next
  cp (hl)
  jp nz,broken
  inc hl
  djnz .name
  ld hl,Local+21
  call highByte
  ld hl,Local+25
  call highByte
  ld a,(Header+8)
  bit 3,a
  jr nz,.desc
  ld hl,Local+14
  ld de,Header+16
  ld b,12
  call same
.desc:
  ld de,(Local+28)
  call addPos
  ld a,(Header+10)
  or a
  jr nz,.deflate
  ld hl,Header+20
  ld de,Header+24
  ld b,3
  call same
.deflate:
  ld hl,Header+20
  ld de,Packed
  call copy3
  ld hl,Header+24
  ld de,Output
  call copy3
  ld hl,(Central)
  ld de,(Pos)
  or a
  sbc hl,de
  ld a,(Central+2)
  ld de,Pos+2
  ex de,hl
  sbc a,(hl)
  jp c,broken
  ex de,hl
  ld de,(Packed)
  sbc hl,de
  ld hl,Packed+2
  sbc a,(hl)
  jp c,broken
  ret

; HL points to a byte position.
; Return record HL, offset A.
record:
  ld a,(hl)
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl
  rlca
  adc hl,hl
  jp c,tooBig
  rrca
  and 127
  ret

copy3:
  ld bc,3
  ldir
  ret

seek:
  ld de,Pos
  call copy3
resetBuf:
  ld hl,Pos
  call record
  ld (Source+33),hl
  set 7,a
  ld (Index),a
  ret

addPos:
  ld hl,(Pos)
  add hl,de
  ld (Pos),hl
  jr nc,resetBuf
  ld hl,Pos+2
  inc (hl)
  jp z,broken
  jr resetBuf

take:
  call next
  ld (hl),a
  inc hl
  djnz take
  ret

getByte:
  push hl
  ld hl,Packed
  call consume
  pop hl
next:
  push hl
  push de
  push bc
  ld a,(Index)
  bit 7,a
  jr z,.ready
  call resetBuf
  call fetch
  ld a,(Index)
  and 127
.ready:
  ld e,a
  inc a
  ld (Index),a
  ld d,0
  ld hl,Pos
  inc (hl)
  jr nz,.load
  inc hl
  inc (hl)
  jr nz,.load
  inc hl
  inc (hl)
.load:
  ld hl,Buffer
  add hl,de
  ld a,(hl)
  pop bc
  pop de
  pop hl
  or a
  ret

fetch:
  push ix
  call poll
  ld de,Buffer
  call dma
  ld de,Source
  ld c,33
  call BDOS
  pop ix
  or a
  jp nz,broken
  ret

; Decrement a little-endian byte
; budget, rejecting underflow.
consume:
  dec (hl)
  ld a,(hl)
  inc a
  ret nz
  inc hl
  dec (hl)
  ld a,(hl)
  inc a
  ret nz
  inc hl
  dec (hl)
  ld a,(hl)
  inc a
  jp z,broken
  ret
