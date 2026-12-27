; Pack a LIVE service or the exporter.
; LOW.BIN starts at 0100h. HIGH.BIN
; starts with a page of addresses,
; followed by the same code at 0200h.
; Keep the low image and a sorted list
; of addresses whose high byte moves.

          ORG   $0100
Bdos      EQU   5
Image     EQU   $1000
Bias      EQU   Image-$0200
Fix       EQU   $7000
Limit     EQU   $B000
Window    EQU   13
First     EQU   $7A

  ld sp,Top
  ld e,$FF
  ld c,45        ; return disk errors
  call Bdos
  ld c,25
  call Bdos
  cp 2           ; never write SYSTEM
  jp z,failed
  ld hl,(6)
  ld de,Limit
  or a
  sbc hl,de
  jp c,failed
  ld hl,Message
  ld (Reason),hl
  call load
  ld hl,Layout
  ld (Reason),hl
  ld hl,Image
  ld (Start),hl
  ld hl,(Finish)
  ld (Stop),hl
  ld hl,(Entry)
  ld a,h
  or l           ; no INIT for LIVEX
  jp z,export
  ld hl,(Common)
  ld a,h
  or l
  call nz,editor
  ld ix,Entry
  call service
  jp commit

; Read one page of build information.
; Change its nonzero words from TAS
; addresses to pointers into Image.

load:
  ld hl,HighName
  call open
  ld hl,Finish
  call read
  ld hl,Second
  call read
  ld hl,Finish
  ld b,22

.adjust:
  ld a,(hl)
  inc hl
  or (hl)
  jr z,.next
  ld a,(hl)
  cp 2           ; below the high image
  jp c,failed
  add a,HIGH(Bias)
  jp c,failed
  ld (hl),a

.next:
  inc hl
  djnz .adjust
  ld hl,(Finish)
  ld de,Image
  or a
  sbc hl,de
  jp c,failed
  jp z,failed
  ld hl,(Finish)
  ld de,Fix-128
  or a
  sbc hl,de
  jp nc,failed

; Keep HIGH open while reading LOW.
; Both files must end on the record
; containing the last image byte.

  ld hl,Fcb
  ld de,HighFcb
  ld bc,36
  ldir
  ld hl,LowName
  call open
  ld hl,Image
  ld ix,Fix

.record:
  push ix        ; BDOS changes IX
  push hl
  call read
  ld hl,Buffer
  call dma
  ld de,HighFcb
  ld c,20
  call Bdos
  or a
  jp nz,failed
  pop hl
  pop ix
  ld de,Buffer
  ld b,128

.byte:
  ld a,(de)
  sub (hl)
  jr z,.same
  dec a
  jp nz,failed   ; must differ by one
  ld (ix+0),l
  ld (ix+1),h
  inc ix
  inc ix
  push ix
  pop af         ; high byte of IX
  cp HIGH(Limit)
  jp nc,failed

.same:
  inc de
  inc hl
  djnz .byte
  ld de,(Finish)
  or a
  sbc hl,de
  add hl,de
  jr c,.record
  ld (ix+0),$FF  ; end marker
  ld (ix+1),$FF
  ld de,Fcb
  call eof
  ld de,HighFcb

eof:
  ld c,20
  call Bdos
  cp 1
  jp nz,failed
  ret

; LIVEX keeps the low assembly. Its
; loader needs the original addresses
; of fixups after the first page.

export:
  ld hl,Image+256
  call seek
  ld de,(Stop)

.word:
  call current
  jr nc,.end
  ld a,l
  call emit
  ld a,h
  sub HIGH(Image)-1
  call emit
  inc ix
  inc ix
  jr .word

.end:
  xor a
  call emit
  xor a
  call emit
  ld hl,XName
  call save
  jp commit

; Seek to the first fixup at or past
; HL. Current returns HL and carry if
; this fixup belongs to the section.

seek:
  ld ix,Fix
  ex de,hl

.loop:
  ld l,(ix+0)
  ld h,(ix+1)
  or a
  sbc hl,de
  ret nc
  inc ix
  inc ix
  jr .loop

current:
  ld l,(ix+0)
  ld h,(ix+1)
  push de
  ld de,(Stop)
  or a
  sbc hl,de
  pop de
  ld l,(ix+0)
  ld h,(ix+1)
  ret

; Process banks from last to first.
; Their relocation data can overwrite
; the start of a bank already saved.

editor:
  ld hl,(Banks)
  ld a,l
  or a
  jp nz,failed
  ld a,h
  sub HIGH(Image)
  jp z,failed
  jp c,failed
  cp 31
  jp nc,failed
  ld (Base),a
  ld de,(Common)
  or a
  sbc hl,de
  jp c,failed
  ld hl,(Records)
  ld de,4
  add hl,de
  ld de,(Common)
  or a
  sbc hl,de
  jp nz,failed
  ld hl,(Checks)
  ld de,144
  add hl,de
  ld de,(Records)
  or a
  sbc hl,de
  jp nz,failed
  ld a,4

.loop:
  ld (Number),a
  dec a
  add a,a
  add a,a
  add a,a
  ld e,a
  ld d,0
  ld ix,Banks
  add ix,de
  ld a,(Number)
  dec a
  ld b,a
  ld a,(Banks+1)
  jr z,.placed

.advance:
  add a,Window
  djnz .advance

.placed:
  cp (ix+1)
  jp nz,failed
  ld a,(ix+0)
  or a
  jp nz,failed
  ld l,(ix+0)
  ld h,(ix+1)
  ld (Start),hl
  ld l,(ix+2)
  ld h,(ix+3)
  ld (Stop),hl
  ld de,(Finish)
  ex de,hl
  or a
  sbc hl,de
  jp c,failed
  ex de,hl
  ld de,(Start)
  or a
  sbc hl,de
  jp c,failed
  ld a,l
  and 31
  jp nz,failed
  ld de,Window*256
  ex de,hl
  or a
  sbc hl,de
  jp c,failed
  ex de,hl
  ld hl,(Start)
  ld bc,8
  add hl,bc
  ld (hl),e      ; space after bank
  inc hl
  ld (hl),d
  ld bc,4
  add ix,bc
  call service
  ld a,(Number)
  dec a
  jp nz,.loop
  ld (Number),a
  ld hl,Image
  ld (Start),hl
  ld hl,(Common)
  ld (Stop),hl
  ex de,hl
  ld hl,Image+30*256
  or a
  sbc hl,de
  jp c,failed
  ld (Image+8),hl
  ret

; IX names INIT and REMOVE. Fill the
; header with offsets from this start.

service:
  ld hl,(Start)
  push hl
  pop iy
  ld (iy+1),4
  ex de,hl
  ld l,(ix+0)
  ld h,(ix+1)
  or a
  sbc hl,de
  call entryOk
  ld (iy+15),l
  ld (iy+16),h
  ld l,(ix+2)
  ld h,(ix+3)
  or a
  sbc hl,de
  call entryOk
  ld (iy+4),l
  ld (iy+5),h
  ld hl,(Stop)
  or a
  sbc hl,de
  jp c,failed
  ld (iy+6),l
  ld (iy+7),h
  ld hl,(Start)
  call seek
  ld (Initial),ix
  ld hl,(Start)
  ld bc,24       ; before the body
  add hl,bc
  ld (Previous),hl
  ld de,(Stop)

; Each gap is a string of FF bytes
; followed by a remainder, even zero.

.fix:
  call current
  jr nc,.done
  ld a,(iy+25)
  cp 'E'
  jr nz,.page
  ld a,(iy+26)
  cp 'X'
  jr nz,.page
  ld a,(iy+27)
  dec a
  jr nz,.page
  push hl
  ld bc,(Start)
  or a
  sbc hl,bc
  ld a,h
  or a
  jr nz,.ok
  ld a,l
  cp 29
  jp z,failed
  cp 30
  jp z,failed

.ok:
  pop hl

.page:
  ld a,(hl)
  dec a          ; page zero
  call mapPage
  ld (hl),a
  ld bc,(Previous)
  ld (Previous),hl
  or a
  sbc hl,bc
  jp c,failed
  jp z,failed
  ld bc,255

.gap:
  or a
  sbc hl,bc
  jr c,.last
  ld a,255
  call emit
  jr .gap

.last:
  add hl,bc
  ld a,l
  call emit
  inc ix
  inc ix
  jr .fix

.done:
  push de
  ld hl,(Stop)
  ex de,hl
  or a
  sbc hl,de
  ld (iy+10),l
  ld (iy+11),h
  ld a,(Number)
  or a
  call nz,bankCrc
  pop de
  ld hl,(Start)
  ld bc,17
  add hl,bc
  push de
  ld de,SvcName
  ld bc,8
  ldir
  call valid
  pop de
  ld hl,SvcName
  jp save

entryOk:
  jp c,failed
  push hl
  add hl,de
  ld bc,(Stop)
  or a
  sbc hl,bc
  jp nc,failed
  pop hl
  or a
  ret

; Never pass an arbitrary name or a
; wildcard from a header to Delete.

valid:
  ld a,(Base)
  or a
  jr z,.plain
  ld hl,EdNames
  ld a,(Number)
  add a,a
  add a,a
  add a,a
  ld e,a
  ld d,0
  add hl,de
  ld de,SvcName
  ld b,8

.check:
  ld a,(de)
  cp (hl)
  jp nz,failed
  inc hl
  inc de
  djnz .check
  ret

.plain:
  ld hl,Names

.next:
  ld a,(hl)
  or a
  jp z,failed
  ld de,SvcName
  ld b,8

.letter:
  ld a,(de)
  cp (hl)
  inc de
  inc hl
  jr nz,.skip
  djnz .letter
  ret

.skip:
  dec b
  ld c,b
  ld b,0
  add hl,bc
  jr .next

Names:    DB    "LIVE    ","LIVE_DBG"
          DB    "LIVE_DSK","LIVE_SAV"
          DB    0
EdNames:  DB    "LIVE_ED ","LIVE_OV1"
          DB    "LIVE_OV2","LIVE_OV3"
          DB    "LIVE_OV4",0

emit:
  ld (de),a
  inc de
  ld a,d
  cp HIGH(Fix)
  jp nc,failed
  ret

; All four linked bank ranges map to
; one window. Common code is linked
; relative to the page above it.

mapPage:
  ld b,a
  ld a,(Base)
  or a
  ld c,a
  ld a,b
  ret z
  sub c
  cp 4*Window
  jr nc,.common

.mod:
  cp Window
  jr c,.bank
  sub Window
  jr .mod

.common:
  ld a,b
  add a,Window

.bank:
  ld b,a
  ld a,(Number)
  or a
  ld a,b
  ret nz
  sub Window
  ret

; The loader counts 32-byte units past
; the first 32 bytes. It checks each
; bank at 18 possible window bases.

bankCrc:
  ld a,(Number)
  dec a
  ld e,a
  ld d,0
  ld hl,(Records)
  add hl,de
  push hl
  ld hl,(Checks)
  add hl,de
  add hl,de
  ld (CrcPtr),hl
  ld hl,(Stop)
  ld de,(Start)
  or a
  sbc hl,de
  ld de,32
  or a
  sbc hl,de
  jp c,failed
  jp z,failed
  ld (Count),hl
  ld b,5

.shift:
  srl h
  rr l
  djnz .shift
  ld a,l
  pop hl
  ld (hl),a
  ld a,First
  call move
  ld b,18

.page:
  push bc
  ld hl,(Start)
  ld de,32
  add hl,de
  ex de,hl
  ld bc,(Count)
  ld hl,0        ; CRC-16/XMODEM

.byte:
  ld a,(de)
  inc de
  xor h
  ld h,a
  push bc
  ld b,8

.bit:
  add hl,hl
  jr nc,.next
  ld a,h
  xor $10
  ld h,a
  ld a,l
  xor $21
  ld l,a

.next:
  djnz .bit
  pop bc
  dec bc
  ld a,b
  or c
  jr nz,.byte
  ex de,hl
  ld hl,(CrcPtr)
  ld (hl),e
  inc hl
  ld (hl),d
  ld de,7        ; next row of four
  add hl,de
  ld (CrcPtr),hl
  ld a,1
  call move
  pop bc
  djnz .page
  ld a,256-First-18

; Add A to every relocatable page.

move:
  ld b,a
  ld ix,(Initial)

.loop:
  call current
  ret nc
  ld a,(hl)
  add a,b
  ld (hl),a
  inc ix
  inc ix
  jr .loop

; Write Start up to DE. Clear the
; unused tail of the final record.

save:
  push hl
  ld (Last),de
  ld hl,(Start)
  ex de,hl
  or a
  sbc hl,de
  ld a,l
  neg
  and 127
  jr z,.ready
  ld b,a
  ld hl,(Last)

.pad:
  ld (hl),0
  inc hl
  djnz .pad

.ready:
  pop hl
  call stage
  ld hl,(Start)

.write:
  push hl
  call dma
  ld c,21
  call file
  or a
  jp nz,failed
  pop hl
  ld de,128
  add hl,de
  ld de,(Last)
  or a
  sbc hl,de
  add hl,de
  jr c,.write
  ld c,16
  call file
  inc a
  jp z,failed
  ld hl,Layout
  ld (Reason),hl
  jp advance

%INCLUDE "lvfiles.asm"

open:
  call name
  ld c,15
  call file
  inc a
  jp z,failed
  ret

name:
  ld de,Fcb+1
  ld bc,11
  ldir
  ld hl,Fcb+12
  ld (hl),0
  ld de,Fcb+13
  ld bc,23
  ldir
  ret

read:
  call dma
  ld c,20
  call file
  or a
  jp nz,failed
  ret

dma:
  ex de,hl
  ld c,26
  jp Bdos

file:
  ld de,Fcb
  jp Bdos

failed:
  ld de,(Reason)

report:
  ld c,9
  call Bdos
  ld de,$FF00
  ld c,108
  call Bdos
  jp 0

Reason:   DW    Setup
Setup:    DB    "Check drive and RAM$"
Message:  DB    "LIVE pack failed",13,10
          DB    "Check input files$"
Layout:   DB    "Bad LIVE layout$"
LowName:  DB    "LOW     BIN"
HighName: DB    "HIGH    BIN"
XName:
  DB "LIVEX   COM"
SvcName:  DS    8
          DB    "SVC"
Base:     DB    0
Number:   DB    0
Start:    DW    0
Stop:     DW    0
Last:     DW    0
Previous: DW    0
Initial:  DW    0
Count:    DW    0
CrcPtr:   DW    0
Fcb:      DS    36
HighFcb:  DS    36
Buffer:   DS    128

; The first page of HIGH.BIN.

Finish:   DW    0
Entry:    DW    0,0
Common:   DW    0
Checks:   DW    0
Records:  DW    0
Banks:    DS    32
          DS    128-44
Second:   DS    128
          DS    128
Top:
