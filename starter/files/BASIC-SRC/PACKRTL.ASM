; Build the module directory and library
; from the ordinary and shifted images.
; Reserve 20 KiB below the directory,
; then two 4 KiB assembly buffers.

  ORG $100
  jp pack
Bdos      EQU   5
Image     EQU   $2000
DirBuf EQU   $7000
Plain     EQU   $8000
Moved     EQU   $9000
%include "DISK.INC"
%include "CRC.INC"
%include "RTMAP.INC"
%include "RELOC.INC"

Output:   DB    "BASEC   RTL"
Index:    DB    "RTL     INC"
Header:   DB    "BZRL",1
          DS    123
IdLine:   DB    "RL_ID EQU "
IdEnd:

pack:
  ld hl,Header
  ld de,Image
  ld bc,128
  ldir
  ld (cursor),de
  ld hl,DirBuf
  ld (row),hl

; CON and GO share one address space
; with the optional channel extensions.
; Keep this pair until the last slice.

  call pair
  DB "CONSOLE "
  call module
  DB "CON",0
  DW 3,GOTOADDR-$103
  DW ZCON-GOTOADDR+$100,ZConFix
  call module
  DB "GO",0
  DW GOTOADDR-$100,XBreak-GOTOADDR
  DW ZCON-XBreak+$100+ZConFix,ZGoFix
%include "RTCOPY.INC"
  call pair
  DB "CONSOLE "
  call module
  DB "BK",0
  DW XBreak-$100,XFiles-XBreak,0,0
  call module
  DB "CH",0
  DW XFiles-$100,XInput-XFiles,0,0
  call module
  DB "CI",0
  DW XInput-$100,ZCON-XInput+$100,0,0
  call discard
  call pair
  DB "WATCH   "
  call module
  DB "WA",0
  DW 0,ZWA,0,0
  call pair
  DB "KEY     "
  call module
  DB "KY",0
  DW 0,ZKY,0,0

; The first record is outside the CRC.
; Preserve the original identity using
; CRC(original) XOR original identity.

  ld hl,(cursor)
  ld de,Image+128
  or a
  sbc hl,de
  ld b,h
  ld c,l
  ex de,hl
  call crc
  ld hl,(Sign)
  ld a,l
  xor $C9^$4C
  ld l,a
  ld a,h
  xor $DB^$AC
  ld h,a
  ld (Image+5),hl
  push hl
  ld de,(row)
  ld hl,IdLine
  ld bc,IdEnd-IdLine
  ldir
  pop hl
  call number
  ld a,13
  ld (de),a
  inc de
  ld a,10
  ld (de),a
  inc de
  ld a,26
  ld (de),a
  inc de
  ld (row),de

; Pad the tail of the last record only.

  ld hl,(cursor)
pad:
  ld a,l
  and 127
  jr z,padded
  ld (hl),26
  inc hl
  jr pad
padded:
  ld de,Image
  or a
  sbc hl,de
  add hl,hl
  ld c,h
  ld b,0
  ld hl,Output
  call store

  ld hl,(row)
  ld de,DirBuf
  or a
  sbc hl,de
  push hl
  ld b,h
  ld c,l
  ld hl,DirBuf
  ld de,Image
  ldir
  pop hl
  ld de,127
  add hl,de
  add hl,hl
  ld c,h
  ld b,0
  ld hl,Index
  jp save
