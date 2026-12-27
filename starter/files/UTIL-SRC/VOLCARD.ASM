; Blocks on the card, by the ROM's
; TN_BLOCK. Lba is the block's number.

; Block Lba into HL's 512 bytes, or HL's
; bytes to it. Carry: it failed.

get:
  ld b,0
  jr block

put:
  ld b,1

block:
  ld de,Lba
  ld c,TN_BLOCK
  jp TEC_SVC

; Point Lba at the header, or at the
; start of the descriptor at HL.

header:
  ld hl,Pad      ; zeros

origin:
  ld de,4
  add hl,de
  ld de,Lba
  ld bc,4
  ldir
  ret

nextBlk:
  ld hl,(Lba)
  inc hl
  ld (Lba),hl
  ld a,h
  or l
  ret nz
  ld hl,(Lba+2)
  inc hl
  ld (Lba+2),hl
  ret

; Read the last block of the volume in
; Fresh. Carry: the card has no such
; block.

lastBlk:
  ld a,$FF
  ld (Lba),a
  ld a,(Fresh+9)
  dec a          ; length / 256 - 1
  ld e,a
  ld d,0
  ld hl,(Fresh+5)
  add hl,de
  ld (Lba+1),hl
  ld a,(Fresh+7)
  adc a,d
  ld (Lba+3),a
  ld hl,Buf
  jr get

; Count the files, the 4 KiB blocks they
; use and any entry at all in the
; directory of the volume in Desc: 512
; entries in 32 blocks.

scan:
  ld hl,Desc
  call origin
  ld b,32

.block:
  push bc
  ld hl,Buf
  call get
  jr c,rdErr
  ld hl,Buf
  ld b,16

.entry:
  push bc
  ld a,(hl)
  cp $E5         ; a free entry
  jr z,.free
  ld a,1
  ld (Holds),a
  push hl
  ld de,12
  add hl,de
  ld a,(hl)      ; the extent, two to
  and $1E        ; an entry
  ld c,a
  inc hl
  inc hl
  ld a,(hl)      ; its high bits
  and $3F
  or c
  jr nz,.used    ; not a file's first
  ld de,(Files)
  inc de
  ld (Files),de

.used:
  inc hl
  inc hl         ; the block numbers
  ld b,8

.word:
  ld a,(hl)
  inc hl
  or (hl)
  inc hl
  jr z,.none
  ld de,(Blocks)
  inc de
  ld (Blocks),de

.none:
  djnz .word
  pop hl

.free:
  ld de,32
  add hl,de
  pop bc
  djnz .entry
  call nextBlk
  pop bc
  djnz .block
  ret

rdErr:
  ld de,ReadMsg
  jp fail

; Erase the directory of the volume in
; Fresh, reading each block back. No
; volume on the card holds these blocks
; until block 0 names them.

erase:
  ld hl,Fresh
  call origin
  ld hl,Buf
  ld de,Buf+1
  ld bc,511
  ld (hl),$E5
  ldir
  ld b,32

.block:
  push bc
  ld hl,Buf
  call put
  jr c,wrErr
  ld hl,Buf
  call get
  jr c,wrErr
  ld hl,Buf
  ld bc,2        ; 2 x 256 bytes

.byte:
  ld a,(hl)
  cp $E5
  jr nz,wrErr
  inc hl
  djnz .byte
  dec c
  jr nz,.byte
  call nextBlk
  pop bc
  djnz .block
  ret

wrErr:
  ld de,OldKept
  jp fail

; Write New to block 0, read it back and
; restart. DE is the message for that.
; If the card holds neither table, put
; the old one back.

commit:
  push de
  call sum
  ld hl,New
  call putTab
  sbc a,a        ; FFh: it failed
  ld (Bad),a
  call which
  jr z,.new
  jr c,wrErr
  ld hl,Old
  call putTab
  call which
  jr z,.new
  jr c,wrErr
  ld de,Damaged
  jp fail

.new:
  pop de
  ld a,(Bad)
  or a
  jr z,.told
  ld de,NewKept

.told:
  call say
  ld bc,0        ; about a second

.wait:
  ex (sp),hl
  ex (sp),hl
  dec bc
  ld a,b
  or c
  jr nz,.wait
  di             ; BIOS cold boot
  ld hl,(1)
  dec hl
  dec hl
  dec hl
  jp (hl)

putTab:
  push hl
  call header
  pop hl
  jp put

; Which table does block 0 hold? Z: New.
; Carry: Old. Neither: some other bytes,
; or it can't be read.

which:
  call getTab
  call c,getTab  ; once more
  jr c,.none
  ld hl,New
  call same
  ret z
  ld hl,Old
  call same
  scf
  jr z,.old

.none:
  or a           ; no carry

.old:
  ld a,1
  inc a          ; NZ, keeps carry
  ret

getTab:
  call header
  ld hl,Buf
  jp get

; Compare Buf with the 512 bytes at HL.
; Z: the same.

same:
  ld de,Buf
  ld bc,2

.byte:
  ld a,(de)
  cp (hl)
  ret nz
  inc de
  inc hl
  djnz .byte
  dec c
  jr nz,.byte
  ret
