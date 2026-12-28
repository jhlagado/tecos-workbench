; MAKEROM.COM does the parts of BUILD
; that TAS can't.
;
; MAKEROM /W writes WSBASE.ASM from the
;   word PROBE.ASM puts at C000h
; MAKEROM /P takes the ROM out of
;   TECOS.BIN and fills it to 16 KiB
; MAKEROM /C deletes all that BUILD
;   makes

  ORG $0100

BDOS      EQU   5
CR        EQU   13
LF        EQU   10
FULL      EQU   $4000

; TECOS.BIN loads here. It can't be over
; 32 KiB and a record.

Image     EQU   $1000
Limit     EQU   Image+$8080

start:
  ld sp,Image    ; below TECOS.BIN
  ld a,($83)     ; the letter after /
  cp 'W'
  jr z,write
  cp 'P'
  jr z,pack
  cp 'C'
  ld de,Use
  jp nz,fail     ; none: say how
  ld hl,Built
  call drop      ; the two .BIN
  ld de,GoneMsg
  jp finish

; Write the workspace's address. The old
; ROM file goes first, so that a build
; that stops leaves none.

write:
  ld hl,RomName
  call delete
  ld hl,ProbeBin
  call open

; C000h lies 4000h in from 8000h.

  ld hl,FULL/128
  ld (Fcb+33),hl ; its record number
  ld de,Buffer
  ld c,26
  call BDOS
  ld c,33        ; read random
  call file
  or a
  jp nz,badFile
  ld hl,(Buffer) ; WSBASE
  ld de,Digits
  ld a,h
  call hex
  ld a,l
  call hex
  ld hl,BaseName
  ld de,Text
  ld b,1         ; one record
  call save
  jp 0

; Take the ROM out of TECOS.BIN: before
; it lies the empty workspace, after it
; its length, FFh and the zeros that
; fill the last record.

pack:
  ld hl,(6)      ; the TPA's end
  ld de,Limit
  or a
  sbc hl,de      ; room for it?
  ld de,MemMsg
  jp c,fail
  ld hl,BinName
  call open
  ld de,Image

.read:
  push de
  ld c,26
  call BDOS
  ld c,20
  call file
  pop de
  or a
  jr nz,.end
  ld hl,128
  add hl,de
  ex de,hl
  ld hl,Limit
  or a
  sbc hl,de
  jr nc,.read    ; more to load
  jp badFile

.end:
  dec a          ; 1 is the end
  jp nz,badFile
  ex de,hl
  ld bc,128

.zeros:
  dec hl
  ld a,(hl)
  or a
  jr nz,.mark
  dec bc
  ld a,b         ; any to fill?
  or c
  jr nz,.zeros
  jp badFile

.mark:
  inc a          ; FFh?
  jp nz,badFile
  dec hl
  ld d,(hl)
  dec hl
  ld e,(hl)      ; DE = bytes used
  ld (Used),de
  push hl        ; the first free byte
  ld hl,FULL
  or a
  sbc hl,de
  jp c,badFile
  ld (Free),hl   ; and the count to
  ld b,h         ; fill
  ld c,l
  pop hl
  push hl

.fill:
  ld a,b
  or c
  jr z,.filled
  ld (hl),$FF    ; as an empty chip
  inc hl
  dec bc
  jr .fill

; The ROM must start with its jump and
; then TNA, the mark programs check.

.filled:
  pop hl
  ld de,(Used)
  or a
  sbc hl,de
  ld (From),hl   ; the ROM's first byte
  inc hl         ; over the jump
  inc hl
  inc hl
  ld de,Sign
  ld b,3

.sign:
  ld a,(de)
  cp (hl)
  jp nz,badFile
  inc hl
  inc de
  djnz .sign

  ld hl,RomName
  ld de,(From)
  ld b,FULL/128
  call save
  ld hl,Scraps
  call drop
  ld de,UsedMsg
  ld hl,(Used)
  call count
  ld de,FreeMsg
  ld hl,(Free)
  call count
  ld hl,(From)   ; against the ROM that
  ld de,$C000    ; is running

.same:
  ld a,(de)
  cp (hl)
  ld bc,DiffMsg
  jr nz,.say
  inc hl
  inc de
  ld a,d
  or e
  jr nz,.same
  ld bc,SameMsg

.say:
  ld d,b
  ld e,c

finish:
  ld c,9
  call BDOS
  jp 0

; Neither of these is what BUILD makes.

badFile:
  ld de,BadMsg

; Print DE and end with FF00h, so that
; the rest of BUILD's line is skipped.

fail:
  ld c,9
  call BDOS
  ld de,$FF00
  ld c,108
  call BDOS
  jp 0

; Print the message at DE and HL.

count:
  push hl
  ld c,9
  call BDOS
  pop hl
  call number
  ld de,Crlf
  ld c,9
  jp BDOS

; HL in decimal. Divide by 10 a bit at a
; time: A holds the remainder, which is
; the last digit, and the call prints
; the digits before it first.

number:
  xor a
  ld b,16

.bit:
  add hl,hl
  rla
  cp 10
  jr c,.next
  sub 10
  inc l

.next:
  djnz .bit
  push af        ; the last digit
  ld a,h
  or l
  call nz,number
  pop af
  add a,'0'
  ld e,a
  ld c,2
  jp BDOS

; A as two hex digits at DE.

hex:
  push af
  rrca
  rrca
  rrca
  rrca
  call .digit
  pop af

.digit:
  and 15
  add a,$90      ; to hex
  daa
  adc a,$40
  daa
  ld (de),a
  inc de
  ret

; Write B records from DE to the file
; named at HL.

save:
  push bc
  push de
  push hl
  call delete
  pop hl
  call name
  ld c,22        ; make
  call file
  inc a
  jr z,.full

.next:
  pop de
  push de
  ld c,26
  call BDOS
  ld c,21        ; write
  call file
  or a
  jr nz,.full
  pop hl
  ld de,128
  add hl,de
  pop bc
  dec b          ; one record less
  push bc
  push hl
  jr nz,.next
  pop hl
  pop bc
  ld c,16        ; close
  call file
  inc a
  ret nz

.full:
  ld hl,RomName
  call delete
  ld de,FullMsg
  jp fail

; Open the file named at HL.

open:
  call name
  ld c,15
  call file
  inc a
  ret nz
  ld de,NoneMsg
  jp fail

; Delete the files listed at HL, up to a
; zero.

drop:
  ld a,(hl)
  or a
  ret z
  push hl
  call delete
  pop hl
  ld de,11
  add hl,de
  jr drop        ; the next name

delete:
  call name
  ld c,19

file:
  ld de,Fcb
  jp BDOS

; The name at HL in a clean FCB.

name:
  ld de,Fcb+1
  ld bc,11
  ldir
  ld b,24
  xor a

.clear:
  ld (de),a
  inc de
  djnz .clear
  ret

Use:      DB    "MAKEROM /W /P /C$"
MemMsg:   DB    "Not enough memory$"
NoneMsg:  DB    "Nothing built yet$"
BadMsg:   DB    "Not a Tecos build$"
FullMsg:  DB    "Disk is full$"
GoneMsg:  DB    "Builds deleted$"
UsedMsg:  DB    "TECOS.ROM made",CR,LF
          DB    "Bytes used $"
FreeMsg:  DB    "Bytes free $"
SameMsg:  DB    "Same as this ROM$"
DiffMsg:  DB    "Not the ROM in use$"
Crlf:     DB    CR,LF,"$"
Sign:     DB    "TNA"

; WSBASE.ASM's one line.

Text:     DB    "WSBASE EQU $"
Digits:   DB    "0000",CR,LF,26
  DS 128-($-Text),26

; What BUILD makes, from the last file
; to keep to those /P deletes.

Built:
RomName:  DB    "TECOS   ROM"
BaseName: DB    "WSBASE  ASM"
          DB    "TECOS   TBG"
          DB    "MAKEROM COM"
          DB    "MAKEROM TBG"
Scraps:
ProbeBin: DB    "PROBE   BIN"
          DB    "PROBE   TBG"
BinName:  DB    "TECOS   BIN"
          DB    0
Used:     DW    0
Free:     DW    0
From:     DW    0
Fcb:      DS    36
Buffer    EQU   $0080
