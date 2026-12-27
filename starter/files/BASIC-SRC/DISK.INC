failed:
  ld de,Message
  ld c,9
  call Bdos
  ld de,$FF00
  ld c,108
  call Bdos
  jp 0

; HL points at the output name and BC
; counts records starting at Image.

save:
  call store
  jp 0
store:
  push bc
  push hl
  call name
  ld c,19        ; remove old output
  call file
  pop hl
  call name
  ld c,22        ; create
  call file
  inc a
  jr z,failed
  pop bc
  ld hl,Image
write:
  push bc
  push hl
  call dma
  ld c,21        ; write sequential
  call file
  or a
  jr nz,failed
  pop hl
  ld de,128
  add hl,de
  pop bc
  dec bc
  ld a,b
  or c
  jr nz,write
  ld c,16        ; close
  call file
  inc a
  jr z,failed
  ret

; Initialise the default-drive FCB.
; Return HL just past the name.

name:
  ld de,Fcb+1
  ld bc,11
  ldir
  push hl
  ld hl,Fcb+12
  ld (hl),0
  ld de,Fcb+13
  ld bc,23
  ldir
  pop hl
  ret

dma:
  ex de,hl
  ld c,26
  jp Bdos
file:
  ld de,Fcb
  jp Bdos

Fcb:      DS    36
Message:  DB    "Build failed",13,10,"$"

; Remove only the named file.

erase:
  call name
  ld c,19
  jp file

; HL points to the name. Read into DE
; below the page boundary BC. Return
; HL just past the last record.

fetch:
  ld a,b
  ld (ceiling),a
  push de
  call name
  ld c,15
  call file
  inc a
  jp z,failed
  pop hl
more:
  ld a,(ceiling)
  cp h
  jp c,failed
  jp z,failed
  push hl
  call dma
  ld c,20
  call file
  pop hl
  cp 1
  ret z
  or a
  jp nz,failed
  ld de,128
  add hl,de
  jr more

ceiling:  DB    0
