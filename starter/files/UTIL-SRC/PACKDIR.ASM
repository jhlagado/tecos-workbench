; Volume listing and checks for ZIP.
; An index entry holds the 11-byte name,
; CRC, size and archive position in 4, 3
; and 3 bytes.

; Free records on the archive's drive.
; Keep the count at Free and select the
; drive to pack for the raw search.
room:
  ld a,(Archive)
  dec a
  call select
  ld de,Free
  call dma
  ld a,(Archive)
  dec a
  ld e,a
  ld c,46
  call BDOS
  or a
  jp nz,diskErr
  ld a,(Drive)
  dec a
select:
  ld e,a
  ld c,14
  call BDOS
  or a
  jp nz,diskErr
  ret

dma:
  ld c,26
  jp BDOS

; Directory search for FCB DE. Z when
; nothing matches, else A is the slot
; plus one. H tells a disk error from an
; ordinary miss.
lookup:
  call BDOS
  inc a
  ret nz
  ld a,h
  or a
  jp nz,diskErr
  ret

; Visit every directory entry. Index
; user area 0 and note the others.
scan:
  ld de,Data
  call dma
  ld de,Raw      ; any drive or user
  ld c,17
.next:
  call lookup
  ret z
  dec a
  rrca
  rrca
  rrca           ; slot times 32
  ld e,a
  ld d,0
  ld hl,Data
  add hl,de
  ld a,(hl)
  inc hl
  or a
  jr z,.file
  cp 32          ; not a user area
  jr nc,.more
  ld (Others),a
  jr .more
.file:
  call addName
.more:
  call poll
  ld c,18
  jr .next

; Add name HL unless another extent has
; already done so. Drop its attributes.
addName:
  push hl
  ld b,11
.strip:
  res 7,(hl)
  inc hl
  djnz .strip
  pop de
  ld hl,Index
.find:
  ld bc,(Last)
  or a
  sbc hl,bc
  add hl,bc
  jr z,.append
  push hl
  push de
  ld b,11
  call same
  pop de
  pop hl
  ret z
  ld bc,ENTRYLEN
  add hl,bc
  jr .find
.append:
  ex de,hl
  ld bc,11
  ldir
  ld hl,ENTRYLEN-11
  add hl,de
  ld (Last),hl
  ld hl,(Count)
  inc hl
  ld (Count),hl
  ld (Count+2),hl
  ret

; Call HL for each index entry with its
; name in File, in Text and on row 0.
each:
  ld (Step),hl
  ld hl,Index
.next:
  ld (Entry),hl
  ld de,(Last)
  or a
  sbc hl,de
  ret z
  call pick
  ld hl,(Step)
  call jump
  ld hl,(Entry)
  ld de,ENTRYLEN
  add hl,de
  jr .next
jump:
  jp (hl)

pick:
  ld hl,(Entry)
  ld de,File
  ld a,(Drive)
  ld (de),a
  inc de
  ld bc,11
  ldir

; Show the 8.3 name at File+1.
showName:
  ld hl,File+1
  ld de,Text
  ld b,8
  call field
  ld a,(hl)
  cp ' '
  jr z,.end      ; no type
  ld a,'.'
  ld (de),a
  inc de
  ld b,3
  call field
.end:
  xor a
  ld (de),a
  ex de,hl
  ld de,Text
  sbc hl,de
  ld a,l
  ld (NameLen),a
  ex de,hl
  jp title

; Copy a name field without its spaces.
field:
  ld a,(hl)
  inc hl
  cp ' '
  jr z,.next
  ld (de),a
  inc de
.next:
  djnz field
  ret

; Check each input before counting
; its records.
check:
  call nameOK
  call measure
  ld de,(Need)
  add hl,de
  ld (Need),hl
  jp c,full
  jp poll

; Apply the same desktop rules to the
; archive and its members. File holds
; the FCB and Text the displayed name.
nameOK:
  ld hl,Text
.char:
  ld a,(hl)
  or a
  jr z,.parse
  inc hl
  cp 33
  jr c,badFile
  cp '"'
  jr z,badFile
  cp '?'
  jr z,badFile
  cp 127
  jr z,badFile
  cp 'a'
  jr c,.char
  cp 'z'+1
  jr c,badFile
  jr .char
.parse:
  ld hl,Text
  ld de,Trial
  ld c,TN_PARSE
  call TEC_SVC
  jr c,badFile
  ld hl,File+1
  ld a,(hl)
  cp ' '
  jr z,badFile
  ld de,Trial+1
  ld b,11
  call same
  jr nz,badFile

; Windows keeps six names for devices,
; whatever the type. COM and LPT, the
; last two, take a digit from 1 to 9.
  ld hl,Devices
  ld c,6
.device:
  push hl
  ld de,File+1
  ld b,3
  call same
  pop hl
  jr nz,.other
  ld a,c
  cp 3
  ld a,(de)
  jr nc,.whole
  sub '1'
  cp 9
  jr nc,.other
  inc de
  ld a,(de)
.whole:
  cp ' '
  jr z,badFile
.other:
  inc hl
  inc hl
  inc hl
  dec c
  jr nz,.device
  ret
badFile:
  ld hl,BadName
  jp error

; The headers need at least one record
; beyond the files.
fits:
  ld a,(Free+2)
  or a
  ret nz
  ld hl,(Need)
  ld de,(Free)
  sbc hl,de
  ret c
  jp full
