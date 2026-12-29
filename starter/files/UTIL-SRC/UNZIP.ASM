; UNZIP archive [d:]
%INCLUDE "../../src/abi.inc"
          ORG   $0100
BDOS      EQU   5
WINDOW    EQU   $3000
WRAP      EQU   $B0

main:
  ld hl,(ABITAB)
  ld de,$4E54    ; TN
  or a
  sbc hl,de
  jp nz,failed
  ld hl,(ABITAB+2)
  ld de,$0641    ; A, major 6
  sbc hl,de
  jp nz,failed
  ld a,(ABIMIN)
  cp 11          ; TN_ROW
  jp c,failed
  ld c,TN_INFO
  call TEC_SVC
  ld a,b
  and HWBLCD+HWBGLCD+HWBVDC
  ld (Panel),a
  jr z,keys      ; TTY uses BDOS 6
  ld a,b
  and HWBMTX
keys:
  ld (Matrix),a
  ld hl,(6)
ceiling:
  ld de,Top
  or a
  sbc hl,de
  ld hl,LowMem
  jp c,report
  ld sp,Top
  call panelCls
  ld e,$FF
  ld c,45
  call BDOS
  ld c,25
  call BDOS
  ld (Home),a
  inc a
  ld (Drive),a

  ld hl,$80
  ld e,(hl)
  ld d,0
  inc hl
  push hl
  add hl,de
  ld (hl),0
  pop hl
  call spaces
  push hl
  ld de,Source
  call parse
  jp c,usage
  ld a,(hl)
  or a
  jr z,.open
  cp ' '
  jp nz,usage
  ld (hl),0
  inc hl
  call spaces
  or a
  jr z,.open
  sub 'A'
  cp 16
  jp nc,usage
  inc a
  ld (Drive),a
  inc hl
  ld a,(hl)
  cp ':'
  jp nz,usage
  inc hl
  call spaces
  or a
  jp nz,usage
.open:
  pop hl
  call title
  ld de,Source
  ld c,15
  call lookup
  ld hl,Missing
  jp z,error
  ld de,Source
  ld c,35
  call lookup    ; H distinguishes error
  ld a,(Source+35)
  or a
  jr nz,tooBig
  ld hl,(Source+33)
  ld (Records),hl
  ld a,(Source)
  or a
  jr nz,.named
  ld a,(Home)
  inc a
  ld (Source),a
.named:
  ld hl,Checking
  call status
  ld hl,Hint
  ld b,2
  call row
  call capacity
  call zipDir
  call walk
  ld a,1
  ld (Writing),a
  call walk
  ld hl,$81
  call spaces
  call title
  ld hl,Done
  call result
  ld de,0
  jr exit

spaces:
  ld a,(hl)
  cp ' '
  ret nz
  inc hl
  jr spaces

; Return at delimiter, carry for
; wildcards or a missing base.
parse:
  push de
  ld c,TN_PARSE
  call TEC_SVC
  pop de
  ret c
  inc de
  ld a,(de)
  cp ' '
  scf
  ret z
  ex de,hl
  ld bc,11
  ld a,'?'
  cpir
  ex de,hl
  scf
  ret z
  or a
  ret

usage:
  ld hl,Use
  jr error
tooBig:
  ld hl,Large
  jr badZip
broken:
  ld hl,Invalid
badZip:
  ld a,(Trial+1)
  or a
  jp nz,retryEnd
  jr error
diskErr:
  ld hl,DiskMsg
  jr error
cancel:
  ld hl,Stopped
error:
  ld sp,Top
  push hl
  ld a,(Pending)
  or a
  jr z,.clean
  call discard
  inc a
  jr nz,.clean
  pop hl
  jr leftover
.clean:
  pop hl
  call result
  ld de,$FF00
exit:
  push de
  ld a,(Home)
  ld e,a
  ld c,14
  call BDOS
  pop de
  jr leave
report:
  call status
failed:
  ld de,$FF00
leave:
  ld c,108
  call BDOS
  jp 0

; Name any unremoved file on row 2.
leftover:
  call status
  ld hl,Temp+4
  ld de,LeftMsg+9
  ld bc,5
  ldir
  ld hl,LeftMsg
  ld b,2
  call row
  ld de,$FF00
  jr exit

poll:
  ld a,(Matrix)
  or a
  jr z,.direct
  ld a,$FD
  in a,($FE)
  bit 4,a
  ld a,12
  jr z,.stop
  ld a,$FE
  in a,($FE)
  bit 1,a
  ret nz
  ld a,$EF
  in a,($FE)
  bit 6,a
  ret nz
  ld a,38
.stop:
  ld (KBLAST),a
  jp cancel
.direct:
  ld e,$FF
  ld c,6
  call BDOS
  cp 27
  jp z,cancel
  cp 3
  jp z,cancel
  ret

result:
  push hl
  ld hl,Blank
  ld b,2
  call row
  pop hl
status:
  ld b,1
  jr row
title:
  ; Keep raw names intact for header
  ; comparison. Fold only the display.
  ld de,Line
  ld b,20
.copy:
  ld a,(hl)
  or a
  jr nz,.char
  ld a,' '
  jr .put
.char:
  inc hl
  cp 32
  jr c,.unknown
  cp 127
  jr nc,.unknown
  cp 'a'
  jr c,.put
  cp 'z'+1
  jr nc,.put
  sub 32
  jr .put
.unknown:
  ld a,'?'
.put:
  ld (de),a
  inc de
  djnz .copy
  ld b,0
  jr showRow
row:
  ld de,Line
  ld c,20
.next:
  ld a,(hl)
  or a
  jr z,.pad
  inc hl
  jr .put
.pad:
  ld a,' '
.put:
  ld (de),a
  inc de
  dec c
  jr nz,.next
showRow:
  ld hl,Line
  ld a,(Panel)
  or a
  jr z,.raw
  ld d,b
  ld e,0
  ld b,20
  ld c,TN_ROW
  jp TEC_SVC
.raw:
  ld c,TN_LCD
  jp TEC_SVC

%INCLUDE "panel.asm"
%INCLUDE "archive.asm"
%INCLUDE "zipname.asm"
%INCLUDE "zipdisk.asm"

Messages:
Use:      DB    "UNZIP file.zip [d:]",0
LowMem:   DB    "Need more memory",0
Missing:  DB    "Archive not found",0
Checking: DB    "Checking archive",0
Hint:     DB    "Esc or Ctrl-C stops",0
Unpack:   DB    "Unpacking",0
Done:     DB    "Unzip complete",0
Large:    DB    "File too large",0
Invalid:  DB    "Damaged ZIP",0
DiskMsg:  DB    "Disk error",0
Stopped:  DB    "Cancelled",0
Full:     DB    "Disk full",0
NoDir:    DB    "Directory full",0
Exists:   DB    "File already exists",0
Twice:    DB    "Duplicate name",0
BadPath:  DB    "Invalid path",0
BadName:  DB    "Need an 8.3 name",0
Crypt:    DB    "Encrypted file",0
Multi:    DB    "Split archive",0
Wide:     DB    "ZIP64 unsupported",0
Method:   DB    "Unsupported method",0
BadCRC:   DB    "CRC mismatch",0
NoTemp:   DB    "No temp name free",0
Mac:      DB    "__MACOSX/",0
Store:    DB    ".DS_Store",0
Blank:    DB    0
Raw:      DB    '?'

Controls:
LeftMsg:  DB    "Check UNZ00000.$$$",0
Trial:    DW    0
Reason:   DW    Invalid
Writing:  DB    0
Pending:  DB    0
RootSet:  DB    0
Names:    DW    WINDOW
Temp:     DB    0,"UNZ00000$$$"
          DS    24
Line:     DS    20
Panel:    DS    1

%INCLUDE "inflate.asm"

Matrix    EQU   limit
Home      EQU   Matrix+1
Drive     EQU   Home+1
Source    EQU   Drive+1
Target    EQU   Source+36
Records   EQU   Target+36
Slots     EQU   Records+2
Remain    EQU   Slots+2
Mask      EQU   Remain+3
ExtMask   EQU   Mask+1
EndPos    EQU   ExtMask+1
Central   EQU   EndPos+3
Count     EQU   Central+3
Entries   EQU   Count+2
NextPos   EQU   Entries+2
Pos       EQU   NextPos+3
Index     EQU   Pos+3
Output    EQU   Index+1
Packed    EQU   Output+3
CRC       EQU   Packed+3
Used      EQU   CRC+4
Header    EQU   Used+1
Local     EQU   Header+46
Leaf      EQU   Local+30
Path      EQU   Leaf+2
Root      EQU   Path+256
Buffer    EQU   Root+256
Data      EQU   Buffer+128
WorkEnd   EQU   Data+128
Stack     EQU   $B000
Top       EQU   Stack+512
