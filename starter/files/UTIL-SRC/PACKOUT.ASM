; Archive output for ZIP.

; Make the archive under the first free
; temporary name.
create:
  ld hl,Temp+12
  ld b,24
  xor a
.zero:
  ld (hl),a
  inc hl
  djnz .zero
  ld a,(Archive)
  ld (Temp),a
.pick:
  ld a,'?'       ; any extent
  ld (Temp+12),a
  ld de,Temp
  call find17
  jr z,.make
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
  xor a
  ld (Temp+12),a
  ld de,Temp
  ld c,22
  call lookup
  jp z,dirFull
  ld a,1
  ld (Pending),a
  ret

putName:
  ld de,Text
  ld a,(NameLen)
  jr put
putRec:
  ld de,Data
  ld a,128

; Append A bytes from DE, 1 to 128.
put:
  push af
  ld hl,Pos
  add a,(hl)
  ld (hl),a
  jr nc,.placed
  inc hl
  inc (hl)
  jr nz,.placed
  inc hl
  inc (hl)
.placed:
  pop af
.more:
  ; Copy up to the end of the buffer.
  ld c,a
  ld a,(Used)
  ld l,a
  ld h,0
  ld a,128
  sub l          ; space left
  cp c
  jr c,.part
  ld a,c
.part:
  ld b,a
  ld a,c
  sub b
  push af        ; bytes still to copy
  ld a,l
  add a,b
  ld (Used),a
  ld c,b
  ld b,0
  push bc
  ld bc,OutBuf
  add hl,bc
  pop bc
  ex de,hl
  ldir
  ex de,hl
  cp 128
  call z,save
  pop af
  jr nz,.more
  ret

; Write the full buffer. Keep DE.
save:
  push de
  xor a
  ld (Used),a
  call poll
  ld de,OutBuf
  call dma
  ld de,Temp
  ld c,21
  call BDOS
  pop de
  or a
  ret z
  dec a
  jr z,dirFull
  dec a
  jp z,full
  jp diskErr
dirFull:
  ld hl,NoDir
  jp error

; Central directory entry for the file
; at Entry.
listing:
  ld hl,(Entry)
  ld de,11
  add hl,de
  ld de,Crc
  ld bc,4
  ldir
  ld de,Size
  ld c,3
  ldir
  ld de,Offset
  ld c,3
  ldir
  ld hl,Size
  ld de,Packed
  ld c,3
  ldir
  ld de,Head
  ld a,46
  call put
  jp putName

; Write the directory and end record.
; A comment of spaces fills the last
; CP/M record, so nothing follows it.
finish:
  ld hl,Pos
  ld de,DirPos
  ld bc,3
  ldir
  ld hl,listing
  call each
  ld hl,(Pos)
  ld de,(DirPos)
  or a
  sbc hl,de
  ld (DirSize),hl
  ld a,(Pos+2)
  ld hl,DirPos+2
  sbc a,(hl)
  ld (DirSize+2),a
  ld a,(Used)
  add a,22
  neg
  and 127
  ld (Comment),a
  ld de,EndRec
  ld a,22
  call put
  ld hl,Data
  ld b,128
.space:
  ld (hl),' '
  inc hl
  djnz .space
  ld de,Data
  ld a,(Comment)
  or a
  call nz,put

  ; Rename only a complete archive.
  call poll
  call close
  inc a
  jp z,diskErr
  ld hl,Archive
  ld de,Temp+16
  ld bc,12
  ldir
  xor a
  ld (Pending),a
  ld de,Temp
  ld c,23
  call BDOS
  inc a
  jr nz,.flush
  ; Some extents may already have the
  ; new name. Show both and keep both.
  call heading
  ld hl,RenMsg
  jp leftover
.flush:
  ld c,48        ; flush to the card
  jp bdosOk

close:
  ld de,Temp
  ld c,16
  jp BDOS
