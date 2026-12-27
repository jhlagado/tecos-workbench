; The volume table in block 0. Old is
; the card's copy, New the one to write.

; Descriptors in block 0.

BLOCK0    EQU   15

; Read block 0 into Old and New. Refuse
; one the ROM would not accept, which
; means the card has been changed.

loadTab:
  ld hl,Old
  call get
  jp c,rdErr
  ld hl,Old
  ld de,New
  ld bc,512
  ldir
  call sum
  ld de,(Old+20)
  or a
  sbc hl,de
  jr nz,.bad
  ld hl,Old
  ld de,Magic
  ld b,9

.same:
  ld a,(de)
  cp (hl)
  jr nz,.bad
  inc hl
  inc de
  djnz .same
  ret

.bad:
  ld de,Broken
  jp fail

; Put New's checksum in it, the sum of
; its other bytes, and return it in HL.

sum:
  ld hl,0
  ld (New+20),hl
  ld de,New
  ld bc,2        ; 2 x 256 bytes

.add:
  ld a,(de)
  inc de
  add a,l
  ld l,a
  jr nc,.next
  inc h

.next:
  djnz .add
  dec c
  jr nz,.add
  ld (New+20),hl
  ret

; Volume A's descriptor into Desc, with
; the drive it is on now.

describe:
  ld e,a
  ld hl,Desc
  ld c,TN_DESC
  call TEC_SVC
  ret nc
  jp rdErr

; Look for the name at DE. Z: found,
; described in Desc and numbered in
; Index.

find:
  ld (Want),de
  xor a

.next:
  ld (Index),a
  ld hl,Old+14
  cp (hl)
  jr z,.none
  call describe
  ld hl,(Want)
  ld de,Label
  call same11
  ret z
  ld a,(Index)
  inc a
  jr .next

.none:
  or 1           ; NZ
  ret

; Compare the names at HL and DE. Z:
; the same.

same11:
  ld b,11

.byte:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz .byte
  ret

; Require the volume Name to be there.

known:
  ld de,Name
  call find
  ret z
  ld de,NoneMsg
  jr about1

; Refuse Name for a new volume if it is
; taken, or is SYSTEM.

vacant:
  call isSystem
  ld de,Name
  call find
  ret nz
  ld de,Exists
  jr about1

isSystem:
  ld hl,Name
  ld de,System
  call same11
  ret nz

locked:
  ld de,LockMsg

about1:
  jp about

; Require Name to be a volume that may
; change and whose descriptor is in
; block 0. Return the descriptor in HL.

editable:
  call known
  call isSystem
  ld a,(Desc+14)
  cp 2           ; on C:?
  jr nz,.free
  ld a,(Desc+12)
  cp 4           ; 8 MiB: fixed there
  jp z,locked

.free:
  ld a,(Index)
  cp BLOCK0
  jr c,slot

tooMany:
  ld de,Many
  jp fail

; Descriptor A of block 0, in New.

slot:
  ld l,a
  ld h,0
  add hl,hl      ; 32 bytes each
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,hl
  ld de,New+32
  add hl,de
  ret

; BC = the bytes from descriptor DE to
; the end of New. Keeps DE.

tailLen:
  ld hl,Pad
  or a
  sbc hl,de
  ld b,h
  ld c,l
  ret

; Complete Fresh with an unused id and
; the first gap that holds it, and put
; it in New in card order. Volumes start
; on 1 MiB boundaries, 2048 blocks, as
; TECVOL's do. DE counts those units.

place:
  ld c,0

.id:
  inc c          ; try the next id
  ld hl,New+32
  ld a,(New+14)
  ld b,a

.try:
  ld a,(hl)
  sub c
  inc hl
  or (hl)
  inc hl
  or (hl)
  inc hl
  or (hl)
  jr z,.id       ; taken
  ld de,29
  add hl,de
  djnz .try
  ld a,c
  ld (Fresh),a

  ld ix,New+32
  ld a,(New+14)
  ld b,a
  ld de,1        ; past the table

.vol:
  call units     ; this one's start
  sbc hl,de      ; the gap before it
  jr c,.on
  ld a,(Fresh+9)
  rrca
  rrca
  rrca           ; 2 or 8 units
  ld c,a
  ld a,h
  or a
  jr nz,.put     ; ample
  ld a,l
  cp c
  jr nc,.put     ; it fits

.on:
  call units
  ld a,(ix+5)    ; a part unit?
  and 7
  or (ix+4)
  jr z,.whole
  inc hl         ; round it up

.whole:
  ld a,(ix+9)
  rrca
  rrca
  rrca
  ld e,a
  ld d,0
  add hl,de      ; past this volume
  ex de,hl
  push bc
  ld bc,32
  add ix,bc
  pop bc
  djnz .vol

.put:
  ex de,hl       ; units to blocks
  xor a
  add hl,hl
  adc a,a
  add hl,hl
  adc a,a
  add hl,hl
  adc a,a
  ld (Fresh+5),hl
  ld (Fresh+7),a
  push ix
  pop de         ; its descriptor
  call tailLen
  push de

; Move the rest up one. This also copies
; the 32 bytes below over the new one.

  ld hl,LastSrc
  ld de,LastTo
  lddr
  pop de
  ld hl,Fresh
  ld bc,32
  ldir
  ld hl,New+14
  inc (hl)

; Set the container's length to the last
; volume's end. Block 0 holds them all.

length:
  ld a,(New+14)
  dec a
  call slot
  ld de,4        ; its start
  add hl,de
  ld de,New+16
  ld bc,4
  ldir
  inc hl
  ld a,(hl)      ; its length / 256
  ld hl,New+17
  add a,(hl)
  ld (hl),a
  ret nc
  inc hl
  inc (hl)
  ret nz
  inc hl
  inc (hl)
  ret

; HL = the start of the volume at IX in
; units of 2048 blocks, rounded down.
; Carry clear. Keeps BC and DE.

units:
  ld l,(ix+5)
  ld h,(ix+6)
  ld a,(ix+7)
  srl a
  rr h
  rr l
  srl a
  rr h
  rr l
  srl a
  rr h
  rr l
  or a           ; past 64 GiB
  ret z
  jp noRoom
