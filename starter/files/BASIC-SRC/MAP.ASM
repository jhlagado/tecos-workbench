; MAP NAME turns the export trailer of
; NAME.BIN into NAME.INC. Literal bytes
; copy through. Zero introduces a word
; to print in hex, followed by CR LF.
; The trailer ends with its length and
; FF before the zero record padding.

  ORG $100
  jp start
Image     EQU   $2000
Source    EQU   $4000
Bdos      EQU   5
%include "DISK.INC"

; MAP SPACE recovers the large symbol
; files before the next assembly. Only
; discard the names this build writes.

Space:    DB    "SPACE      "
Symbols:  DB    "BASEC   TBG"
          DB    "RUN     TBG"
          DB    "EDIT    TBG"
          DB    "CORE    TBG"
          DB    "BOOT    TBG"
          DB    "FLOW    TBG"
          DB    "LINK    TBG"
          DB    "MAP     TBG"
          DB    "PACKBASETBG"
          DB    "PACKRTL TBG"
Pair:     DB    "HERE    TBG"
          DB    "MOVED   TBG",0

start:
  ld hl,$5D      ; first argument
  ld de,Space
  ld b,11

match:
  ld a,(de)
  cp (hl)
  jr nz,probe
  inc hl
  inc de
  djnz match
  ld hl,Symbols

discard:
  call name      ; HL past this name
  push hl
  ld c,19        ; optional scratch
  call file
  pop hl
  ld a,(hl)
  or a
  jr nz,discard
  ret

probe:
  ld hl,$5D      ; first command name
  ld de,Input
  ld bc,8
  ldir
  ld hl,Input
  ld de,Output
  ld bc,8
  ldir
  ld hl,Output
  call erase
  ld hl,($6D)    ; second argument
  ld de,$5543    ; CU of CUR.INC
  or a
  sbc hl,de
  jp z,select
  ld hl,Input
  ld de,Source
  ld bc,$B000
  call fetch
  ld b,128
skip:
  dec hl
  ld a,(hl)
  or a
  jr nz,tag
  djnz skip
  jp failed
tag:
  cp $FE         ; runtime image
  jr nz,sizing
  push hl        ; discard both maps
  ld hl,Pair
  call discard
  pop hl
  jr keep

sizing:
  cp $FF         ; sizing probe
  jp nz,failed
  push hl
  ld hl,Input
  call erase
  ld hl,Debug
  ld de,Input+8
  ld bc,3
  ldir
  ld hl,Input
  call erase
  pop hl         ; past last record

keep:
  dec hl
  ld b,(hl)
  dec hl
  ld c,(hl)
  ld (limit),hl
  or a
  sbc hl,bc
  jp c,failed
  ld a,h
  cp HIGH(Source)
  jp c,failed
  ld de,Image
next:
  ld a,d
  cp HIGH(Source)-1
  jp nc,failed
  ld bc,(limit)
  or a
  sbc hl,bc
  jr z,done
  jp nc,failed
  add hl,bc
  ld a,(hl)
  inc hl
  or a
  jr z,word
  ld (de),a
  inc de
  jr next

word:
  ld a,'$'
  ld (de),a
  inc de
  inc hl
  ld a,(hl)
  call byte
  dec hl
  ld a,(hl)
  call byte
  inc hl
  inc hl
  ld a,13
  ld (de),a
  inc de
  ld a,10
  ld (de),a
  inc de
  jr next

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

done:
  ld a,26
  ld (de),a
  ex de,hl
  ld de,128-Image
  add hl,de
  add hl,hl
  ld c,h
  ld b,0
  ld hl,Output
  jp save

limit:    DW    0
Input:    DB    "        BIN"
Output:   DB    "        INC"
Debug:    DB    "TBG"

; Write the one include shared by HERE
; and MOVED. The two assemblies differ
; only in their relocation step.

Prefix:   DB    "%include ",34
PreEnd:
Tail:     DB    ".ASM",34,13,10,26
TailEnd:
Current:  DB    "CUR     INC"

Alt:      DB    "ALT"
select:
  ld hl,Input
  call erase
  ld hl,Alt
  ld de,Input+8
  ld bc,3
  ldir
  ld hl,Input
  call erase
  ld hl,Current
  call erase
  ld hl,Prefix
  ld de,Image
  ld bc,PreEnd-Prefix
  ldir
  ld hl,Input
  ld b,8
copy:
  ld a,(hl)
  cp 32
  jr z,suffix
  ld (de),a
  inc de
  inc hl
  djnz copy
suffix:
  ld hl,Tail
  ld bc,TailEnd-Tail
  ldir
  ld hl,Current
  ld bc,1
  jp save
