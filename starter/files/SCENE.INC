; Claim the VDP and show the scene.
; Returns with interrupts disabled.
; Without a VDP the program exits.

Init:
  ld de,Driver
  ld b,5          ; Shadow registers.
  ld c,TN_FIND
  call TEC_SVC
  jr c,NoVdp
  ld de,VDPREG
  add hl,de
  ld de,Reg+1
  ld bc,$0308     ; Bind three jumps.

Bind:
  ldi
  ldi
  inc de
  djnz Bind
  ld b,1
  ld c,TN_VIDEO
  call TEC_SVC
  jr c,NoVdp
  di
  ld b,1
  ld a,$82        ; Blank the display.
  call Reg
  ld hl,TILES
  ld de,$0800
  xor a
  call Fill
  ld hl,COLOURS
  ld de,32
  ld a,$F4
  call Fill
; Reserve an empty sprite list for LIVE
; and colour its inverse characters.
  ld hl,$1B80
  ld de,1
  ld a,$D0
  call Fill
  ld hl,$2010
  ld de,16
  ld a,$71
  call Fill
  call Load
  call Scene
  call Draw

; Write R7 down to R0, so the display
; appears once its tables are set.

  ld hl,Mode+7
  ld b,7

NextReg:
  push bc
  push hl
  ld a,(hl)
  call Reg
  pop hl
  pop bc
  dec hl
  dec b
  jp p,NextReg
  ret

NoVdp:
  pop hl          ; Drop Init's return.
  ret

; Copy each block to its VRAM address.
; A zero address ends the list.

Load:
  ld hl,Blocks

NextBlk:
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld a,d
  or a
  ret z
  ld c,(hl)
  ld b,0
  inc hl
  ex de,hl        ; HL=VRAM, DE=data.
  push de
  push bc
  call Write
  pop bc
  pop hl
  add hl,bc
  jr NextBlk

; Expand count and tile pairs into the
; name table. A zero count ends them.

Scene:
  ld hl,NAMES
  ld de,Runs

NextRun:
  ld a,(de)
  or a
  ret z
  ld c,a
  ld b,0
  inc de
  ld a,(de)
  inc de
  push de
  push hl
  push bc
  ld d,b
  ld e,c
  call Fill
  pop bc
  pop hl
  add hl,bc
  pop de
  jr NextRun

; Bound by Init to VDP.SVC. Each call
; changes AF/BC/DE/HL.

Reg:
  jp 0            ; B=register, A=value

Fill:
  jp 0            ; HL=VRAM, DE=count

Write:
  jp 0            ; HL=VRAM, DE=data

Driver:   DB    "VDP     "
Mode:     DB    0,$C2,6,$90,1,$36,7,$14

; Y, X, shape and colour: jet, drone
; and its engine lights, then the end.

Actors:   DB    127,96,0,11
  DB 127,56,4,8
  DB 127,56,8,15
  DB $D0

; Tiles: 0 sky, 1 star, 2-4 cloud,
; 8 coin, 16-18 hill, 24 grass, 32 brick

Runs:
  DB 37,0,1,1,17,0,1,1
  DB 46,0,1,2,2,3,1,4,6,0,1,1
  DB 41,0,1,1,25,0,1,2,3,3,1,4
  DB 11,0,1,1,44,0,1,1,43,0,1,1
  DB 70,0,1,8,5,0,1,8,5,0,1,8
  DB 5,0,1,8,5,0,1,8,74,0
  DB 1,16,1,17,13,0
  DB 1,16,1,17,14,0
  DB 1,16,2,18,1,17,11,0
  DB 1,16,2,18,1,17,12,0
  DB 1,16,4,18,1,17,9,0
  DB 1,16,4,18,1,17,10,0
  DB 1,16,6,18,1,17,7,0
  DB 1,16,6,18,1,17,5,0
  DB 32,24,160,32
  DB 0

; VRAM address, byte count, data.

Blocks:
  DW COLOURS
  DB 5
  DB $F4,$B4,$C4,$3C,$18

  DW TILES+8
  DB 32
  DB $00,$10,$10,$7C,$10,$10,$00,$00
  DB $00,$07,$1F,$3F,$7F,$7F,$3F,$00
  DB $3C,$FF,$FF,$FF,$FF,$FF,$FF,$00
  DB $00,$E0,$F8,$FC,$FE,$FE,$FC,$00

  DW TILES+64
  DB 8
  DB $3C,$7E,$66,$66,$66,$66,$7E,$3C

  DW TILES+128
  DB 24
  DB $01,$03,$07,$0F,$1F,$3F,$7F,$FF
  DB $80,$C0,$E0,$F0,$F8,$FC,$FE,$FF
  DB $FF,$FF,$FB,$FF,$FF,$DF,$FF,$FF

  DW TILES+192
  DB 8
  DB $FF,$FF,$EE,$44,$00,$00,$10,$00

  DW TILES+256
  DB 8
  DB $FF,$01,$01,$01,$FF,$10,$10,$10

; Each 16x16 shape is its left half,
; then its right half.

  DW SHAPES
  DB 96
  DB $00,$20,$30,$18,$0C,$06,$F7,$7F
  DB $3F,$7F,$F7,$06,$0C,$18,$30,$20
  DB $00,$00,$00,$00,$00,$E0,$F8,$FE
  DB $FF,$FE,$F8,$00,$00,$00,$00,$00

  DB $00,$80,$C0,$60,$38,$1F,$3F,$79
  DB $F9,$7F,$3F,$1F,$18,$30,$00,$00
  DB $00,$01,$03,$06,$1C,$F8,$FC,$9E
  DB $9F,$FE,$FC,$F8,$18,$0C,$00,$00

  DB $00,$00,$00,$00,$00,$00,$00,$06
  DB $06,$00,$00,$00,$00,$00,$00,$00
  DB $00,$00,$00,$00,$00,$00,$00,$60
  DB $60,$00,$00,$00,$00,$00,$00,$00

  DW 0
