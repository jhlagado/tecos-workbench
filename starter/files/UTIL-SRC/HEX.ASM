; HEX B:FILE.BIN
; Up/down move one row, left/right or
; PgUp/PgDn a screen. Esc returns.

%INCLUDE "../../src/abi.inc"

BDOS      EQU   5
Tail      EQU   $80

  ORG $100

start:
  ld c,TN_INFO
  call TEC_SVC
  ld a,h
  cp 2
  jp c,noScreen
  ld (Rows),a
  ld a,l
  ld (Width),a

; Six offset digits, a space and four
; cells per byte. Rows divide a record.

  ld b,2
  cp 23
  jr c,.set
  ld b,4
  cp 39
  jr c,.set
  ld b,8
  cp 71
  jr c,.set
  ld b,16

.set:
  ld a,b
  ld (Stride),a
  ld hl,Tail
  ld e,(hl)
  ld d,0
  inc hl
  add hl,de
  ld (hl),0
  ld hl,Tail+1
  call spaces
  ld (Name),hl
  ld de,File
  ld c,TN_PARSE
  call TEC_SVC
  jp c,usage
  push hl
  call spaces
  pop hl
  jp nz,usage
  ld (hl),0
  ld de,(Name)
  or a
  sbc hl,de
  ld a,l
  cp 15
  jp nc,usage
  ld (Length),a
  ld hl,File+1
  ld a,(hl)
  cp ' '
  jp z,usage
  ld bc,11
  ld a,'?'
  cpir
  jp z,usage
  ld c,15
  call fileOp
  inc a
  jp z,missing
  ld c,35
  call fileOp
  ld a,h         ; size returns 00FFh
  or a
  jp nz,failed
  ld hl,(Random)
  ld (Count),hl
  ld a,(Random+2)
  ld (Full),a
  or a
  jr z,.size
  cp 1
  jp nz,failed
  ld a,h
  or l
  jp nz,failed
  inc a          ; exactly 65536 records

.size:
  or h
  or l
  jp z,empty
  xor a
  ld (Random+2),a
  ld de,Buffer
  ld c,26
  call BDOS

paint:
  ld hl,(Top)
  ld (Random),hl
  ld a,(First)
  ld (Index),a
  xor a
  ld (Row),a
  call blank
  ld hl,Title
  ld bc,5
  ld a,(Length)
  cp 14
  jr nz,.long
  ld a,(Width)
  cp 20
  jr z,.short

.long:
  inc c          ; O in RO

.short:
  ldir
  inc de
  ld hl,(Name)
  ld a,(Length)
  ld c,a
  ldir

.title:
  ld a,(Width)
  cp 40
  jr c,.show
  ld de,Line+22
  ld hl,Hint
  ld bc,17
  ldir
  cp 80
  jr c,.show
  ld hl,More
  ld bc,25
  ldir
  ld hl,(Count)
  ld a,(Full)
  or h
  jr nz,.large
  ld a,l
  cp 128
  jr c,.show

.large:
  ld hl,Large
  ld bc,12
  ldir

.show:
  call show
  jr read

nextRow:
  ld a,(Row)
  ld hl,Rows
  cp (hl)
  jp z,key
  ld a,(Index)
  ld hl,Stride
  add a,(hl)
  and 127
  ld (Index),a
  jr nz,format
  ld hl,(Random)
  call advance
  jr c,pad
  ld (Random),hl

read:
  ld c,33
  call fileOp
  or a
  jp nz,failed

format:
  call blank

; Byte address = record * 128 + index.

  ld hl,(Random)
  srl h
  rr l
  ld a,(Index)
  jr nc,.low
  or $80

.low:
  push af
  ld a,h
  call hexByte
  ld a,l
  call hexByte
  pop af
  call hexByte
  inc de
  ld a,(Index)
  ld l,a
  ld h,0
  ld bc,Buffer
  add hl,bc
  push hl
  ld a,(Stride)
  ld b,a

.bytes:
  ld a,(hl)
  call hexByte
  inc hl
  inc de
  djnz .bytes
  pop hl
  ld a,(Stride)
  ld b,a

.ascii:
  ld a,(hl)
  cp 32
  jr c,.dot
  cp 127
  jr c,.put

.dot:
  ld a,'.'

.put:
  ld (de),a
  inc de
  inc hl
  djnz .ascii
  call show
  jr nextRow

pad:
  call blank
  call show
  ld a,(Row)
  ld hl,Rows
  cp (hl)
  jr nz,pad

key:
  call poll
  jr z,key
  and $DF
  cp 'E'
  jp z,last
  cp 'H'
  jr z,home
  or a
  jp z,pageDown
  cp 27
  jr nz,key
  call suffix
  jp z,leave
  cp '['
  jr z,.arrow
  cp 'O'
  jr nz,key

.arrow:
  call suffix
  ld b,1
  cp 'A'
  jr z,up
  cp 'B'
  jp z,down
  cp 'D'
  jr z,pageUp
  cp 'C'
  jp z,pageDown
  cp 'H'
  jr z,home
  cp 'F'
  jr z,last
  cp '5'
  jr z,.prev
  cp '6'
  jr z,.next
  cp '2'
  jr z,.f10
  cp '1'
  jr nz,key

; CSI 1;5 A/B: Ctrl-Up and Ctrl-Down.

  call suffix
  cp ';'
  jr nz,key
  call suffix
  cp '5'
  jr nz,key
  call suffix
  cp 'A'
  jr z,pageUp
  cp 'B'
  jr z,pageDown
  jr key

; F10 is CSI 21~, all of it.

.f10:
  call suffix
  cp '1'
  jr nz,key
  call suffix
  cp '~'
  jr nz,key
  jp leave

.next:
  call suffix
  jr pageDown

.prev:
  call suffix
  jr pageUp

home:
  ld hl,0
  xor a
  jr position

last:
  ld hl,(Count)
  dec hl
  ld a,(Stride)
  neg
  and 127

position:
  ld (Top),hl
  ld (First),a
  jp paint

pageUp:
  ld a,(Rows)
  dec a
  ld b,a

up:
  ld hl,(Top)
  ld a,(First)
  ld e,a
  ld a,(Stride)
  ld c,a
  ld a,e
  sub c
  jr nc,.save
  ld a,h
  or l
  jp z,paint
  dec hl
  ld (Top),hl
  ld a,128
  sub c

.save:
  ld (First),a
  djnz up
  jp paint

pageDown:
  ld a,(Rows)
  dec a
  ld b,a

down:
  ld a,(First)
  ld hl,Stride
  add a,(hl)
  cp 128
  jr c,.save
  ld hl,(Top)
  call advance
  jp c,paint
  ld (Top),hl
  xor a

.save:
  ld (First),a
  djnz down
  jp paint

; Carry if the following record is
; outside the file, including wrap.

advance:
  inc hl
  ld a,h
  or l
  scf
  ret z
  ld a,(Full)
  or a
  ret nz
  ld de,(Count)
  or a
  sbc hl,de
  add hl,de
  ccf
  ret

hexByte:
  push af
  rrca
  rrca
  rrca
  rrca
  call digit
  pop af

digit:
  and 15
  add a,'0'
  cp '9'+1
  jr c,.put
  add a,7

.put:
  ld (de),a
  inc de
  ret

blank:
  ld hl,Line
  ld de,Line+1
  ld (hl),' '
  ld a,(Width)
  dec a
  ld c,a
  ld b,0
  ldir
  ld de,Line
  ret

show:
  ld a,(Width)
  ld b,a
  ld hl,Row
  ld d,(hl)
  inc (hl)
  ld e,0
  ld hl,Line
  ld c,TN_ROW
  jp TEC_SVC

spaces:
  ld a,(hl)
  cp ' '
  jr nz,.end
  inc hl
  jr spaces

.end:
  or a
  ret

fileOp:
  ld de,File
  jp BDOS

suffix:
  ld b,0

.wait:
  push bc
  call poll
  pop bc
  ret nz
  djnz .wait
  ret

poll:
  ld e,$FF
  ld c,6
  call BDOS
  or a
  ret

noScreen:
  ld de,Display
  jr error

usage:
  ld de,Syntax
  jr error

missing:
  ld de,OpenMsg
  jr error

empty:
  ld de,EmptyMsg
  jr error

failed:
  ld de,ReadMsg

error:
  push de
  call clear
  ld de,Prefix
  ld c,9
  call BDOS
  pop de
  ld c,9
  call BDOS
  ld de,KeyMsg
  ld c,9
  call BDOS

.wait:
  call poll
  jr z,.wait

leave:
  call clear
  ld c,TN_FRESH
  jp TEC_SVC

clear:
  ld de,ClearMsg
  ld c,9
  jp BDOS

Hint:     DB    "Arrows   Esc Back"
More:     DB    "  L/R Page  H Home  E End"
Large:    DB    "  Large file"
Title:    DB    "HEX RO"
ClearMsg: DB    27,"[H",27,"[2J$"
Prefix:   DB    "HEX $"
KeyMsg:   DB    13,10,"Press a key$"
Display:  DB    "needs a display$"
Syntax:   DB    "B:FILE.BIN$"
OpenMsg:  DB    "cannot open$"
EmptyMsg: DB    "empty file$"
ReadMsg:  DB    "read error$"

; Start at the first byte of record 0.

Top:      DW    0
First:    DB    0

; FCB, DMA and widest display row.
; Each field after Line is written
; before use, even on a cold start.

File:
Random    EQU   File+33
Buffer    EQU   File+36
Line      EQU   Buffer+128
Name      EQU   Line+80
Count     EQU   Name+2
Full      EQU   Count+2
Width     EQU   Full+1
Rows      EQU   Width+1
Stride    EQU   Rows+1
Index     EQU   Stride+1
Row       EQU   Index+1
Length    EQU   Row+1
