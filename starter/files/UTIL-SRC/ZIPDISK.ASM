; Count free slots across all users.
; The raw search visits erased entries
; as well as every occupied extent.
capacity:
  ld a,(Drive)
  dec a
  ld e,a
  ld c,14
  call BDOS
  or a
  jp nz,diskErr
  ld c,31
  call BDOS
  ld de,3
  add hl,de
  ld a,(hl)
  ld (Mask),a
  inc hl
  ld a,(hl)
  ld (ExtMask),a
  ld de,Data
  call dma
  ld a,(Drive)
  dec a
  ld e,a
  ld c,46
  call BDOS
  or a
  jp nz,diskErr
  ld hl,Data
  ld de,Remain
  call copy3
  ld hl,0
  ld (Slots),hl
  ld de,Raw
  ld c,17
.scan:
  call lookup
  ret z
  dec a
  rrca
  rrca
  rrca
  ld e,a
  ld d,0
  ld hl,Data
  add hl,de
  ld a,(hl)
  cp $E5
  jr nz,.next
  ld hl,(Slots)
  inc hl
  ld (Slots),hl
.next:
  call poll
  ld c,18
  jr .scan

dma:
  ld c,26
  jp BDOS
find:
  ld c,17
lookup:
  call BDOS
  inc a
  ret nz
  ld a,h
  or a
  jp nz,diskErr
  ret

; History RAM is free until pass two.
; Record the parsed names contiguously.
reserve:
  ld hl,WINDOW
.loop:
  ld de,(Names)
  or a
  sbc hl,de
  add hl,de
  jr z,.append
  push hl
  ld de,Target+1
  call nameEq
  ld hl,Twice
  jp z,error
  pop hl
  ld de,11
  add hl,de
  jr .loop
.append:
  ld hl,$B000-11
  or a
  sbc hl,de
  jp c,tooBig
  ld hl,Target+1
  ld bc,11
  ldir
  ld (Names),de
  ld a,'?'
  ld (Target+12),a
  ld de,Target
  call find
  ld hl,Exists
  jp nz,error

; Charge one directory slot even for
; zero bytes. Otherwise count records
; from the index of the last byte.
  call slot
  ld hl,Output+2
  call isZero3
  ret z
  call consume
  ld hl,Output
  call record
  ; HL = last record. Round down to
  ; a block, then charge one more.
  ld a,(Mask)
  or l
  ld l,a
  inc hl
  ld a,h
  or l
  jp z,tooBig
  ex de,hl
  ld hl,(Remain)
  or a
  sbc hl,de
  ld (Remain),hl
  ld a,(Remain+2)
  sbc a,0
  ld (Remain+2),a
  ld hl,Full
  jp c,error
  ; Last record / 128 gives the last
  ; logical extent (up to 511).
  dec de
  ex de,hl
  add hl,hl
  ld l,h
  ld h,0
  rl h
  ld a,(ExtMask)
  ld e,a
  ld d,0
  inc de         ; extents per slot
.more:
  or a
  sbc hl,de
  ret c
  push hl
  call slot
  pop hl
  jr .more

slot:
  ld hl,(Slots)
  ld a,h
  or l
  jr z,dirFull
  dec hl
  ld (Slots),hl
  ret
dirFull:
  ld hl,NoDir
  jp error

nameEq:
  ld b,11
.next:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz .next
  ret

extract:
  ld de,Data
  call dma
  ld hl,Unpack
  call status
  ld a,(Drive)
  ld (Temp),a
  ld hl,Temp+4
  ld (hl),'0'
  ld de,Temp+5
  ld bc,4
  ldir
.pick:
  ld hl,Temp+1
  ld de,Target+1
  call nameEq
  jr z,.another
  ld a,'?'
  ld (Temp+12),a
  ld de,Temp
  call find
  jr z,.make
.another:
  ld hl,Temp+8
  ld b,5
.digit:
  inc (hl)
  ld a,(hl)
  cp '9'+1
  jr c,.pick
  ld (hl),'0'
  dec hl
  djnz .digit
  ld hl,NoTemp
  jp error
.make:
  ld hl,Temp+12
  ld (hl),0
  ld de,Temp+13
  ld bc,23
  ldir
  ld de,Temp
  ld c,22
  call lookup
  jr z,dirFull
  ld a,1
  ld (Pending),a
  xor a
  ld (Used),a
  dec a
  ld hl,CRC
  ld b,4
.init:
  ld (hl),a
  inc hl
  djnz .init
  ld a,(Header+10)
  or a
  jr z,.store
  call inflate
  jp c,broken
  jr .verify
.store:
  call hasData
  jr z,.verify
  call getByte
  call putByte
  jr .store
.verify:
  call hasData
  jp nz,broken
  dec hl         ; Output before Packed
  call isZero3
  jp nz,broken
  ld hl,CRC
  ld de,Header+16
  ld b,4
.check:
  ld a,(de)
  cpl
  cp (hl)
  jr nz,.bad
  inc hl
  inc de
  djnz .check
  ld a,(Used)
  or a
  jr z,.close
  ld e,a
  ld d,0
  ld hl,Data
  add hl,de
  ld a,128
  sub e
  ld b,a
.pad:
  ld (hl),$1A
  inc hl
  djnz .pad
  call save
.close:
  call poll
  call close
  inc a
  jp z,diskErr
  ld hl,Target
  ld de,Temp+16
  ld bc,12
  ldir
  xor a
  ld (Pending),a
  ld de,Temp
  ld c,23
  call BDOS
  inc a
  ld hl,DiskMsg
  jp z,leftover
  ld c,48
  call BDOS
  or a
  jp nz,diskErr
  ret
.bad:
  ld hl,BadCRC
  jp error

hasData:
  ld hl,Packed+2
; Test high to low, leave HL at low.
isZero3:
  ld a,(hl)
  dec hl
  or (hl)
  dec hl
  or (hl)
  ret

close:
  ld de,Temp
  ld c,16
  jp BDOS
discard:
  call close
  ld de,Temp
  ld c,19
  jp BDOS

; Consume the declared length before
; touching the buffer. Reflected CRC
; in DE:HL, least significant bit first.
putByte:
  push hl
  push de
  push bc
  ld c,a
  ld hl,Output
  call consume
  ld hl,(CRC)
  ld de,(CRC+2)
  ld a,c
  xor l
  ld l,a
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
  ld (CRC),hl
  ld (CRC+2),de
  ld a,(Used)
  ld e,a
  ld d,0
  ld hl,Data
  add hl,de
  ld (hl),c
  inc a
  and 127
  ld (Used),a
  call z,save
  pop bc
  pop de
  pop hl
  or a
  ret

save:
  push ix
  call poll
  ld de,Data
  call dma
  ld de,Temp
  ld c,21
  call BDOS
  pop ix
  or a
  ret z
  dec a
  jp z,dirFull
  dec a
  jp nz,diskErr
  ld hl,Full
  jp error
