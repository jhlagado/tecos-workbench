; The console: messages, numbers and the
; question before a change.

; End a question and return only for
; Enter pressed after it. First every
; key must be up and none may arrive for
; a while, so that a held Enter, a
; repeating terminal key or typing ahead
; can't answer. Esc or Ctrl+C cancels at
; any time.

ask:
  ld de,Hint
  call say

.start:
  ld de,(Quiet)

.quiet:
  push de
  call key
  pop de
  jr nz,.start   ; begin again
  ld a,(Matrix)
  or a
  jr z,.count
  push de
  ld hl,Keys
  ld c,TN_KEYS
  call TEC_SVC
  pop de
  ld hl,Keys
  ld b,8
  xor a

.row:
  or (hl)
  inc hl
  djnz .row
  jr nz,.start   ; a key is down

.count:
  dec de
  ld a,d
  or e
  jr nz,.quiet

.wait:
  call key
  cp CR
  jr nz,.wait
  call crlf
  call getTab    ; still this card?
  jp c,rdErr
  ld hl,Old
  call same
  ret z
  ld de,Swapped
  jp fail

; A key in A, or Z for none.

key:
  ld e,$FF
  ld c,6         ; no wait, no echo
  call BDOS
  cp 3
  jr z,.cancel
  cp ESC
  jr z,.cancel
  or a
  ret

.cancel:
  ld e,$FF       ; the rest of an arrow
  ld c,6
  call BDOS
  or a
  jr nz,.cancel
  call crlf
  ld de,Stopped
  jp fail

; Name and the reason at DE, then leave.
; They take two rows if the two and a
; space pass 20 columns.

about:
  push de
  ld hl,Name
  call putName
  pop hl
  push hl
  ld a,20
  sub b
  ld b,a         ; the columns left

.next:
  ld a,(hl)
  inc hl
  cp '$'
  jr z,.fits
  djnz .next

  call crlf
  jr .rest

.fits:
  call space

.rest:
  pop de
  jp fail

; Desc on one row of 19 columns: name,
; size and drive.

volRow:
  ld hl,Label
  ld b,11

.name:
  ld a,(hl)
  inc hl
  call putC
  djnz .name
  call space
  ld a,(Desc+9)
  call putSize
  call space
  ld a,(Desc+14)
  ld de,NoDrive
  cp 3
  jr nc,say
  add a,'A'
  call putC
  ld a,':'
  jr putC

; A volume's size from its length / 256.

putSize:
  rrca
  rrca
  rrca           ; 2 or 8 MiB
  add a,'0'
  call putC
  ld a,'M'
  jr putC

; The name at HL without its padding.
; B = its length.

putName:
  ld b,0

.next:
  ld a,(hl)
  cp ' '
  ret z
  call putC
  inc hl
  inc b
  ld a,b
  cp 11
  jr nz,.next
  ret

kbytes:
  call number
  ld a,'K'
  jr putC

; HL in decimal.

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
  jr putC

crlf:
  ld a,CR
  call putC
  ld a,LF
  jr putC

space:
  ld a,' '

; Print A. Keeps BC, DE and HL.

putC:
  push hl
  push de
  push bc
  ld e,a
  ld c,2
  call BDOS
  pop bc
  pop de
  pop hl
  ret

; Print the message at DE, to its $.

say:
  ld c,9
  jp BDOS

Use:      DB    "VOL [name]",13,10
          DB    "VOL /N name [8]",13,10
          DB    "VOL /R old new",13,10
          DB    "VOL /D name$"
LowMem:   DB    "Not enough memory$"
OldRom:   DB    "Needs a newer ROM$"
ReadMsg:  DB    "Card read failed$"
Broken:   DB    "Volume table damaged$"
Swapped:  DB    "The card has changed$"
BadMsg:   DB    "Not a volume name$"
NoneMsg:  DB    "is not on the card$"
Exists:   DB    "already exists$"
LockMsg:  DB    "is protected$"
HasMsg:   DB    "still holds files$"
FullMsg:  DB    "Volume table is full$"
Small:    DB    "Card is too small$"
Many:     DB    "Over 15 volumes",13,10
          DB    "VOL can't do this$"
NoDrive:  DB    "none$"
FileMsg:  DB    "Files $"
UsedMsg:  DB    " used $"
FreeMsg:  DB    13,10,"Free $"
MakeQ:    DB    "Create $"
MakeQ2:   DB    " volume$"
NameQ:    DB    "Rename $"
NameQ2:   DB    13,10,"to $"
DropQ:    DB    "Delete $"
Hint:     DB    "?",13,10
          DB    "Enter: yes  Esc: no$"
Wait:     DB    "Please wait",13,10,"$"
Stopped:  DB    "Cancelled$"
Made:     DB    "Created. Restarting$"
Renamed:  DB    "Renamed. Restarting$"
Dropped:  DB    "Deleted. Restarting$"
OldKept:  DB    "Write failed",13,10
          DB    "Old table kept$"
NewKept:  DB    "Write failed",13,10
          DB    "New table is on card"
          DB    13,10,"Restarting$"
Damaged:  DB    "Write failed",13,10
          DB    "Table may be damaged",13,10
          DB    "Check it on a PC$"
System:   DB    "SYSTEM     "
Magic:    DB    "TECOSVOL",1
OnMsg:    DB    "is on drive "
OnDrv:    DB    "A:$"
BootMsg:  DB    "starts on drive "
BootDrv:  DB    "A:$"
EndFile:

; Workspace, cleared at the start. Pad
; keeps 32 zeros after New.

Lba       EQU   EndFile
Quiet     EQU   Lba+4
Matrix    EQU   Quiet+2
Keys      EQU   Matrix+1
Index     EQU   Keys+8
Want      EQU   Index+1
Files     EQU   Want+2
Blocks    EQU   Files+2
Holds     EQU   Blocks+2
Bad       EQU   Holds+1
Other     EQU   Bad+1
Desc      EQU   Other+11
Label     EQU   Desc+16
Fresh     EQU   Desc+32
Name      EQU   Fresh+16
Old       EQU   Fresh+32
New       EQU   Old+512
LastSrc   EQU   New+479
LastTo    EQU   New+511
Pad       EQU   New+512
Buf       EQU   Pad+32
Stack     EQU   Buf+512
Top       EQU   Stack+96
Span      EQU   Stack-Lba-1
ViewEnd   EQU   Top+2540
