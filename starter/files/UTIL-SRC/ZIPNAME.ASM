; Check traversal before
; ignoring desktop housekeeping.
; Carry means skip this entry.
classify:
  ld hl,Path
  ld bc,(Header+28)
  xor a
  cpir
  jp z,pathErr
  ld hl,Path
  ld de,Path
.scan:
  ld a,(hl)
  cp '/'
  jr z,.slash
  inc hl
  ld a,(hl)
  or a
  jr nz,.scan
  call part
  jr .checked
.slash:
  call part
  inc hl
  ld d,h
  ld e,l
  ld a,(hl)
  or a
  jr nz,.scan
.checked:
  ld hl,Path
  ld de,Mac
  call prefix
  jr z,.skip
  ld hl,Path
  ld bc,(Header+28)
  ld a,'/'
  cpir
  jr z,.folder
  ld hl,Path
  jr .leaf
.folder:
  ld a,(hl)
  or a
  jr z,.skip
  push hl
  ld a,'/'
  cpir
  jp z,pathErr
  pop hl
.leaf:
  ld a,(hl)
  cp '.'
  jr nz,.root
  inc hl
  ld a,(hl)
  dec hl
  cp '_'
  jr z,.skip
  ld de,Store
  push hl
  call prefix
  ld a,(hl)
  pop hl
  jp nz,nameErr
  or a
  jp nz,nameErr
.skip:
  scf
  ret

; Remember the leaf across the local
; header comparison.
.root:
  ld (Leaf),hl
  or a
  ret

filename:
  ld hl,Path
  ld bc,(Header+28)
.valid:
  ld a,(hl)
  cp 32
  jp c,pathErr
  cp 92
  jp z,pathErr
  cp ':'
  jp z,pathErr
  inc hl
  dec c
  jr nz,.valid
  ld hl,(Leaf)
  push hl
  ld de,Path
  or a
  sbc hl,de
  ld b,l
  ld hl,Path
  ld de,Root
  ld a,(RootSet)
  or a
  jr nz,.compare
  inc a
  ld (RootSet),a
  ld a,b
  or a
  jr z,.saved
  ld c,b
  ld b,0
  ldir
.saved:
  xor a
  ld (de),a
  jr .file
.compare:
  ld a,b
  or a
  jr z,.end
.loop:
  ld a,(de)
  cp (hl)
  jp nz,pathErr
  inc hl
  inc de
  djnz .loop
.end:
  ld a,(de)
  or a
  jp nz,pathErr
.file:
  pop hl
  push hl
.upper:
  ld a,(hl)
  cp 127
  jr nc,nameErr
  cp 'a'
  jr c,.next
  cp 'z'+1
  jr nc,.next
  sub 32
  ld (hl),a
.next:
  inc hl
  ld a,(hl)
  or a
  jr nz,.upper
  dec hl
  ld a,(hl)
  cp '.'
  jr z,nameErr
  pop hl
  push hl
  call title
  pop hl
  ld de,Target
  call parse
  jr c,nameErr
  ld a,(hl)
  or a
  jr nz,nameErr
  ld a,(Drive)
  ld (Target),a
  or a
  ret

prefix:
  ld a,(de)
  or a
  ret z
  cp (hl)
  ret nz
  inc de
  inc hl
  jr prefix

part:
  push hl
  or a
  sbc hl,de
  jr z,pathErr
  ld a,(de)
  cp '.'
  jr nz,.ok
  dec l
  jr z,pathErr
  dec l
  jr nz,.ok
  inc de
  ld a,(de)
  cp '.'
  jr z,pathErr
.ok:
  pop hl
  ret
pathErr:
  ld hl,BadPath
  jp error
nameErr:
  ld hl,BadName
  jp error
