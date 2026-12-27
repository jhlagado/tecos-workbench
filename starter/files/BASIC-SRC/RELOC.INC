; Load the pair named by the eight
; characters after the call. Only the
; console has a second use.

pair:
  pop hl
  push hl
  ld de,First
  ld bc,8
  ldir
  pop hl
  ld de,Second
  ld bc,8
  ldir
  push hl
  ld hl,First
  ld de,Plain
  ld bc,Moved
  call fetch
  ld hl,Second
  ld de,Moved
  ld bc,$A000
  call fetch
  ld hl,(First)
  ld de,$4F43    ; CO
  or a
  sbc hl,de
  jr nz,discard
  ld a,(First+3)
  cp 'S'         ; CONS, not CONT
  ret z
discard:
  ld hl,First
  call erase
  ld hl,Second
  jp erase

First:    DB    "        BIN"
Second:   DB    "        ALT"
cursor:   DW    0
row:      DW    0
tag:      DW    0
begin:    DW    0
base:     DW    0
finish:   DW    0
prior:    DW    0
kind:     DB    0
offset:   DW    0
size:     DW    0
patch:    DW    0
extra:    DW    0

; Read the name, source offset, code
; length, patch offset and patch length.
; The class of each changed word is
; its delta divided by 0101h minus one.

module:
  pop hl
  ld (tag),hl
skipId:
  ld a,(hl)
  inc hl
  or a
  jr nz,skipId
  ld de,offset
  ld bc,8
  ldir
  push hl
  ld hl,(offset)
  ld de,Plain
  add hl,de
  ld (base),hl
  ld (prior),hl
  ld de,(cursor)
  ld (begin),de
  ld bc,(size)
  push hl
  ldir
  ld (finish),hl
  pop hl
scan:
  ld bc,(finish)
  ld a,h
  cp b
  jr nz,compare
  ld a,l
  cp c
  jp z,complete
compare:
  ld a,(hl)
  set 4,h        ; moved assembly
  cp (hl)
  res 4,h
  jr nz,changed
  inc hl
  jr scan

changed:
  inc hl
  or a
  sbc hl,bc
  jp nc,failed   ; incomplete word
  add hl,bc
  dec hl
  push hl
  push de
  ld c,(hl)
  inc hl
  ld b,(hl)
  set 4,h
  ld d,(hl)
  dec hl
  ld e,(hl)
  ex de,hl
  or a
  sbc hl,bc
  ld a,h
  cp l
  jp nz,failed
  dec a
  cp 7
  jp nc,failed
  ld (kind),a

; GO moves with the console here.
; Its references to itself use class
; one when the compiler separates it.

  ld hl,(tag)
  ld a,(hl)
  cp 'G'
  jr nz,encode
  ld hl,GOTOADDR
  dec hl
  or a
  sbc hl,bc
  jr nc,encode
  ld a,1
  ld (kind),a
encode:
  pop de
  pop hl
  push hl
  ld bc,(prior)
  ld (prior),hl
  or a
  sbc hl,bc
  ld a,h
  or a
  jr nz,escape
  ld a,l
  or a
  jr z,escape
  cp 64
  jr nc,escape
  ld a,(kind)
  cp 4
  jr nc,escape
  rrca
  rrca
  or l
  jr emit
escape:
  ld a,64
  ld (de),a
  inc de
  ld hl,(prior)
  ld bc,(base)
  or a
  sbc hl,bc
  ld a,l
  ld (de),a
  inc de
  ld a,h
  ld (de),a
  inc de
  ld a,(kind)
emit:
  ld (de),a
  inc de
  pop hl
  inc hl
  inc hl
  jp scan

complete:
  xor a
  ld (de),a
  inc de
  ld bc,(extra)
  ld a,b
  or c
  jr z,record
  ld hl,(patch)
  push bc
  ld bc,(finish)
  add hl,bc
  pop bc
  ldir
record:
  ld (cursor),de
  ld a,d
  cp HIGH(DirBuf)
  jp nc,failed

; RL_name, library offset, total bytes
; including fixups, then code bytes.

  ld de,(row)
  ld hl,Prefix
  ld bc,3
  ldir
  ld hl,(tag)
copyId:
  ld a,(hl)
  inc hl
  or a
  jr z,fields
  ld (de),a
  inc de
  jr copyId
fields:
  ld hl,Words
  ld bc,8
  ldir
  ld hl,(begin)
  ld bc,Image
  or a
  sbc hl,bc
  call number
  ld hl,(cursor)
  ld bc,(begin)
  or a
  sbc hl,bc
  call field
  ld hl,(size)
  call field
  ld a,13
  ld (de),a
  inc de
  ld a,10
  ld (de),a
  inc de
  ld (row),de
  ret

Prefix:   DB    "RL_"
Words:    DB    ":",13,10,"  DW "

field:
  ld a,','
  ld (de),a
  inc de
number:
  ld a,'$'
  ld (de),a
  inc de
  ld a,h
  call byte
  ld a,l
byte:
  push af
  rrca
  rrca
  rrca
  rrca
  call digit
  pop af
digit:
  and 15
  add a,$90
  daa
  adc a,$40
  daa
  ld (de),a
  inc de
  ret
