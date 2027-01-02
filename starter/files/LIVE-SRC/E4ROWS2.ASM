.none:
  ld a,(geTag)
  inc a
  jr z,.long
  dec a
  and $BF
  or b
  call gePut
  jr .slot

.long:
  dec a
  call gePut
  ld a,(LnLen)
  call gePut
  ld a,(LnFlags)
  call gePut
  ld a,b
  rlca
  rlca
  call gePut

.slot:
  ld a,b
  or a
  ret z
  ld hl,LnSym
  ld b,2

geBytes:
  ld a,(hl)
  call gePut
  inc hl
  djnz geBytes
  ret

; The row's fields: read, and copied in
; copy mode.

geBody:
  ld a,(LnFlags)
  and 15
  ret z
  ld b,a

.field:
  push bc
  call geMove
  ld b,2         ; tag and slot
  inc a
  jr nz,.bytes
  ld b,8

.bytes:
  call geMove
  ld c,a
  ld a,b
  cp 5           ; the form
  jr nz,.next
  ld a,c
  cp 6
  jr nz,.next
  ld hl,(geX)
  inc hl
  ld (geX),hl

.next:
  djnz .bytes
  pop bc
  djnz .field
  ret

; The new line's fields from AsRefs.

geFields:
  ld a,(AsRefN)
  or a
  ret z
  ld b,a
  ld hl,AsRefs

.field:
  push bc
  push hl
  ld a,(hl)
  cp 16
  jr nc,.full
  ld c,a
  inc hl
  ld a,(hl)
  rlca
  rlca
  rlca
  rlca
  or c
  ld c,a
  inc hl
  inc hl
  ld a,(hl)
  dec a
  jr nz,.full
  ld a,c
  inc hl
  ld b,2
  jr .put

.full:
  pop hl
  push hl
  ld a,255
  ld b,8

.put:
  call gePut
  call geBytes
  pop hl
  ld bc,REFSZ
  add hl,bc
  pop bc
  djnz .field
  ret

; A, the next byte of the rows, written
; again in copy mode. Keeps B and DE.

geMove:
  call geGet
  ld c,a
  ld a,(geMode)
  or a
  ld a,c
  jr nz,gePut
  ret

; A, the next byte. Keeps the rest.

geGet:
  push hl
  ld hl,(geIn)
  ld a,l
  and 127
  call z,geLoad
  inc hl
  ld (geIn),hl
  ld hl,rowBuf
  add a,l
  ld l,a
  jr nc,.byte
  inc h

.byte:
  ld a,(hl)
  pop hl
  ret

; The record of byte HL to rowBuf. Keeps
; all but flags.

geLoad:
  push hl
  push de
  push bc
  push af
  call geNum
  ld de,Fcbs+36
  ld bc,rowBuf
  ld a,F_RREAD
  call apIo
  pop af
  pop bc
  pop de
  pop hl
  ret

; HL divided by 128.

geNum:
  add hl,hl
  ld l,h
  ld h,0
  rl h
  ret

; Append A. Keeps all but flags.

gePut:
  push hl
  push de
  push af
  ld hl,(geOut)
  push hl
  ld a,h
  and 1
  ld h,a
  ld de,CBuf
  add hl,de
  pop de
  inc de
  ld (geOut),de
  pop af
  ld (hl),a
  push af
  ld a,e
  and 127
  call z,geWrite
  pop af
  pop de
  pop hl
  ret

; Write each full record the reader has
; left behind.

geWrite:
  ld hl,(geDone)
  ld de,(geIn)
  call cpHD
  ret nc         ; not read yet
  ld de,128
  add hl,de
  ex de,hl
  ld hl,(geOut)
  call cpHD
  ret c          ; not full yet
  push de
  ld hl,(geDone)
  ld a,F_RWRITE
  call geRec
  pop hl
  ld (geDone),hl
  jr geWrite

; Transfer the record of byte HL between
; the rows and its buffer. A the call.

geRec:
  push bc
  push af
  ld a,h
  and 1
  ld d,a
  ld e,l
  push hl
  ld hl,CBuf
  add hl,de
  ld b,h
  ld c,l
  pop hl
  call geNum
  pop af
  ld de,Fcbs+36
  call apIo
  pop bc
  ret

geDirRd:
  ld de,Fcbs+72
  ld a,F_RREAD

; Transfer A on record HL of the file at
; DE by BC, until it succeeds. Keeps
; BC, DE and HL.

apIo:
  push hl
  push de
  push bc
  push af
  call recIo
  jr nc,.ok
  call ioAsk
  pop af
  pop bc
  pop de
  pop hl
  jr apIo

.ok:
  pop af
  pop bc
  pop de
  pop hl
  ret

; Write every changed slot back, and
; leave the cache empty.

geFlush:
  ld b,0

.slot:
  push bc
  call cBack
  pop bc
  inc b
  ld a,b
  cp CACHEN
  jr nz,.slot
  jp cClear

apValue:
  call apPut
  call vtAt
  ld (hl),e
  inc hl
  ld (hl),d
  ret

; Store A. Preserve ordinary registers.

apPut:
  push hl
  push bc
  push af
  bit 2,a        ; negative equate
  jr z,.bank
  ld a,2

.bank:
  call stAt
  ld c,$FC
  jr .test

.shift:
  rlca
  rlca
  rlc c
  rlc c

.test:
  djnz .shift
  ld b,a
  ld a,(hl)
  and c
  or b
  ld (hl),a
  pop af
  pop bc
  pop hl
  ret
