; ZIP archive.zip [d:]
; Pack the files on a volume into one
; stored archive for the desktop.
%INCLUDE "../../src/abi.inc"
          ORG   $0100
BDOS      EQU   5
CRC_PAGE  EQU   $10
CrcTab    EQU   CRC_PAGE*256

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
  ld hl,(6)      ; TPA ceiling
  ld de,WorkEnd
  or a
  sbc hl,de
  ld hl,LowMem
  jp c,report
  ld sp,Top
  call panelCls
  ld e,$FF
  ld c,45        ; BDOS errors return
  call BDOS
  ld c,25
  call BDOS
  ld (Home),a
  inc a
  ld (Drive),a   ; FCB drive, 1 for A

; Read the archive name, then a drive.
  ld hl,$80
  ld e,(hl)
  ld d,0
  inc hl
  push hl
  add hl,de
  ld (hl),0      ; end the tail
  pop hl
  call spaces
  ld (Shown),hl
  push hl
  ld de,Archive
  ld c,TN_PARSE
  call TEC_SVC
  pop de
  jp c,usage
  ld a,(hl)
  or a
  jr z,.name
  cp ' '
  jp nz,usage
  ld (hl),0      ; end display name
  inc hl
  call spaces
  or a
  jr z,.name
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
.name:
  ; Need a plain name of type ZIP.
  ld hl,Archive+1
  ld a,(hl)
  cp ' '
  jp z,usage
  ld bc,11
  ld a,'?'
  cpir
  jp z,usage
  ld hl,Archive+9
  ld de,ZipType
  ld b,3
  call same
  jp nz,usage
  ld hl,Archive+1
  ld de,File+1
  ld bc,11
  ldir
  call showName
  call nameOK
  ld a,(Archive)
  or a
  jr nz,.drive
  ld a,(Home)
  inc a
  ld (Archive),a    ; name its drive
.drive:
  call heading
  ld hl,Reading
  call status
  ld hl,Hint
  call row2
  ld a,'?'       ; any extent
  ld (Archive+12),a
  ld de,Archive
  call find17
  ld hl,Exists
  jp nz,error

; Check the whole volume before making
; the archive.
  call room
  call scan
  ld hl,(Last)
  ld de,Index
  or a
  sbc hl,de
  ld hl,NoFiles
  jp z,error
  ld hl,check
  call each
  call heading
  call fits

  call makeCrc
  call create
  ld hl,Packing
  call status
  ld hl,pack
  call each
  call finish

  call heading
  ld hl,Done
  call result
  ld a,(Others)
  or a
  ld hl,Areas
  ld b,2
  call nz,row
  ld de,0
  jr exit

heading:
  ld hl,(Shown)
  jp title

spaces:
  ld a,(hl)
  cp ' '
  ret nz
  inc hl
  jr spaces

; Compare B bytes at HL and DE.
; Z when they match.
same:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz same
  ret

usage:
  ld hl,Use
  jr error
full:
  ld hl,DiskFull
  jr error
diskErr:
  ld hl,DiskMsg
  jr error
cancel:
  ld hl,Stopped

; HL is the message. Remove an
; unfinished archive from any depth.
error:
  ld sp,Top
  push hl
  ld a,(Pending)
  or a
  jr z,.clean
  call close
  ld de,Temp
  ld c,19
  call BDOS
  inc a
  jr nz,.clean
  pop hl
  jr leftover
.clean:
  pop hl
  call result
  ld de,$FF00

; DE is the return code.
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

; HL is the message. Name the file that
; could not be removed on row 2.
leftover:
  call status
  ld hl,Temp+4
  ld de,LeftMsg+9
  ld bc,5
  ldir
  ld hl,LeftMsg
  call row2
  ld de,$FF00
  jr exit

; Stop on Esc or Ctrl-C. Scan the
; matrix directly for held keys.
poll:
  ld a,(Matrix)
  or a
  jr z,.direct
  ld a,$FD
  in a,($FE)
  bit 4,a        ; Esc
  ld a,12
  jr z,.stop
  ld a,$FE
  in a,($FE)
  bit 1,a        ; Ctrl
  ret nz
  ld a,$EF
  in a,($FE)
  bit 6,a        ; C
  ret nz
  ld a,38
.stop:
  ; Keep the shell from reading it.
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

; Status line with the hint cleared.
result:
  push hl
  ld hl,Blank
  call row2
  pop hl
status:
  ld b,1
  jr row

; File name on row 0, with "?" for a
; byte that cannot be shown.
title:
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
  jr c,.put
.unknown:
  ld a,'?'
.put:
  ld (de),a
  inc de
  djnz .copy
  ld b,0
  jr showRow

; Message HL on row B, space padded.
row2:
  ld b,2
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
  jr z,.raw      ; serial console
  ld d,b
  ld e,0
  ld b,20
  ld c,TN_ROW
  jp TEC_SVC
.raw:
  ld c,TN_LCD
  jp TEC_SVC

%INCLUDE "panel.asm"
%INCLUDE "packdir.asm"
%INCLUDE "packfile.asm"
%INCLUDE "packout.asm"

Messages:
Use:      DB    "ZIP file.zip [d:]",0
LowMem:   DB    "Need more memory",0
Reading:  DB    "Checking files",0
Hint:     DB    "Esc or Ctrl-C stops",0
Packing:  DB    "Packing",0
Done:     DB    "ZIP complete",0
Areas:    DB    "Other users left out",0
Exists:   DB    "File already exists",0
NoFiles:  DB    "No files to pack",0
BadName:  DB    "Name won't unpack",0
Large:    DB    "File too large",0
Gaps:     DB    "File has gaps",0
DiskFull: DB    "Disk full",0
NoDir:    DB    "Directory full",0
NoTemp:   DB    "No temp name free",0
DiskMsg:  DB    "Disk error",0
RenMsg:
          DB    "Rename failed",0
Stopped:  DB    "Cancelled",0
Blank:    DB    0
ZipType:  DB    "ZIP"
Devices:  DB    "AUXCONNULPRNCOMLPT"
Raw:      DB    '?'

Controls:
LeftMsg:  DB    "Check ZIP00000.$$$",0
Pending:  DB    0
Others:   DB    0
Need:     DW    0
Pos:      DB    0,0,0
Used:     DB    0
Last:     DW    Index

; Central header. Bytes 6 to 31 also
; serve as bytes 4 to 29 of the local
; header. High bytes stay zero.
Head:     DB    "PK",1,2
          DW    20  ; made by, DOS
          DW    10  ; needs 1.0
          DW    0,0 ; flags, stored
          DW    0,$21; 1 Jan 1980
Crc:      DS    4
Packed:   DS    4
Size:     DS    4
NameLen:  DW    0,0 ; name, extra
          DW    0,0,0; comment, disk
          DW    0,0 ; attributes
Offset:   DS    4
LocalSig: DB    "PK",3,4

EndRec:   DB    "PK",5,6
          DW    0,0
Count:    DW    0,0
DirSize:  DS    4
DirPos:   DS    4
Comment:  DW    0
; The low-memory report uses these
; before workspace is available.
Panel:    DB    0
Matrix:   DB    0
Line:     DS    20

; Initialise the FCB tail at create.
Temp:     DB    0,"ZIP00000$$$"
limit:

; Workspace below the CRC table.
Home      EQU   limit+24
Drive     EQU   Home+1
Shown     EQU   Drive+1
Archive   EQU   Shown+2
File      EQU   Archive+36
Trial     EQU   File+36
Entry     EQU   Trial+36
Step      EQU   Entry+2
Work      EQU   Step+2
Left      EQU   Work+2
Free      EQU   Left+2
Text      EQU   Free+3
LowEnd    EQU   Text+13

; Buffers, stack and the file index
; above it. Both volume sizes have 512
; directory entries.
Data      EQU   CrcTab+1024
OutBuf    EQU   Data+128
Stack     EQU   OutBuf+128
Top       EQU   Stack+256
Index     EQU   Top
ENTRYLEN  EQU   21
WorkEnd   EQU   512*ENTRYLEN+Index
