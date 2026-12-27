; SETUP.COM puts this volume's builds on
; C: and keeps the files they replace.
;
; SETUP /I installs, as INSTALL does
; SETUP /R goes back, as REVERT does
; SETUP /C deletes the builds, as CLEAN
;
; Each installed NAME.COM first becomes
; NAME.OLD on C:. FILES.INC lists the
; programs.

%INCLUDE "../../src/abi.inc"
  ORG $0100

BDOS      EQU   5
CR        EQU   13
LF        EQU   10
ESC       EQU   27
SYSDRV    EQU   3

; Polls with no key before Enter counts,
; about 0.1 s at the matrix and 1 s at a
; terminal, past its repeat delay.

KEYWAIT   EQU   60
SERWAIT   EQU   450

start:
  ld sp,Top
  ld e,$FF
  ld c,45        ; return errors
  call BDOS
  ld c,25        ; the drive we're on
  call BDOS
  cp SYSDRV-1
  ld de,OnC
  jp z,fail      ; that is SYSTEM
  ld a,($83)     ; the letter after /
  cp 'I'
  jr z,install
  cp 'R'
  jr z,revert
  cp 'C'
  jr z,clean
  ld de,Use
  jp fail

; Copy every changed build to C: under a
; new name and check it. Only then swap
; the names, so that a full or failing
; card leaves the old programs in place.

install:
  ld hl,changed
  ld de,InstQ
  call choose    ; list and ask
  ld hl,copyNew
  call each
  ld hl,putNew
  call each
  ld de,DoneMsg
  jr finish

; Swap each program with its NAME.OLD.

revert:
  ld hl,hasOld
  ld de,BackQ
  call choose
  ld hl,putOld
  call each
  ld de,BackMsg

finish:
  push de
  ld c,48        ; flush all writes
  call BDOS
  pop de
  call say
  jp 0

; Delete the builds, their .TBG files
; and SETUP itself.

clean:
  ld hl,delHere
  call each
  ld hl,SetName
  ld (Entry),hl
  call delHere
  ld de,GoneMsg
  jr finish

; Mark and list files with the job at
; HL, then ask the question at DE.

choose:
  push de
  xor a
  ld (Count),a   ; none marked yet
  call each
  pop de
  ld a,(Count)
  or a
  jp nz,ask      ; some to change
  ld de,NoneMsg
  jp fail

; Call the job at HL for each file, with
; its name at (Entry) and its mark at
; (Flag).

each:
  ld (Job),hl    ; called by .go
  ld hl,Files
  ld de,Flags

.next:
  ld a,(hl)      ; 0 ends the list
  or a
  ret z
  ld (Entry),hl
  ld (Flag),de
  push hl
  push de
  ld hl,(Job)
  call .go
  pop de
  inc de
  pop hl
  ld bc,11       ; the next name
  add hl,bc
  jr .next

.go:
  jp (hl)

; Job: mark a build here that differs
; from C:'s.

changed:
  xor a
  ld de,FcbA
  call ownName
  call open
  jr z,noMark    ; not built
  call putName
  ld a,SYSDRV
  ld de,FcbB
  call ownName
  xor a
  ld de,FcbA
  call ownName
  call same      ; against C:'s
  ld de,NewMsg
  jr nz,mark
  ld de,SameMsg
  call say

noMark:
  xor a
  jr setMark

mark:
  call say
  ld hl,Count
  inc (hl)       ; one more
  ld a,1

setMark:
  ld hl,(Flag)
  ld (hl),a      ; 1 to change it
  ret

; Job: mark a program with a .OLD.

hasOld:
  ld a,SYSDRV
  ld de,FcbA
  ld hl,OldType
  call typeName
  call open
  jr z,noMark
  call putName
  ld de,Crlf
  jr mark

; Job: copy a marked build to C:NAME.NEW
; and compare the two.

copyNew:
  call marked
  ret z
  call pair      ; fresh FCBs
  ld de,FcbB
  ld c,19        ; a stray one
  call BDOS
  call pair
  call open
  jp z,.bad
  ld de,FcbB
  ld c,22        ; make
  call BDOS
  inc a
  jp z,.bad

.next:
  ld hl,BufA
  ld de,FcbA
  call read
  jr nz,.end
  ld de,FcbB
  ld c,21        ; write from BufA
  call BDOS
  or a
  jr z,.next     ; more to copy
  jr .bad

.end:
  dec a          ; 1 is the end
  jr nz,.bad
  ld de,FcbB
  ld c,16
  call BDOS
  inc a
  jr z,.bad
  call pair
  call same
  ret z

.bad:
  ld hl,dropNew
  call each
  ld de,KeptMsg
  jp fail

; Name the build in FcbB and FcbA, the
; copy on C: first. DE = FcbA.

pair:
  ld a,SYSDRV
  ld de,FcbB
  ld hl,NewType
  call typeName
  xor a
  ld de,FcbA
  jp ownName

; Job: delete a marked C:NAME.NEW.

dropNew:
  call marked
  ret z
  ld hl,NewType
  jp delSys

; Job: NAME.COM becomes NAME.OLD, then
; NAME.NEW becomes NAME.COM.

putNew:
  call marked
  ret z
  ld hl,OldType
  call delSys
  ld hl,0
  ld de,OldType
  call rename
  call present   ; it must be gone
  jr nz,stop     ; it is not
  ld hl,NewType
  ld de,0
  call rename
  ret nz         ; the new one is in
  ld hl,OldType  ; put it back
  ld de,0
  call rename

; Name the file that would not change.
; Copies of the rest are dropped.

stop:
  call putName
  ld de,Crlf
  call say
  ld hl,dropNew
  call each
  ld de,StopMsg
  jp fail

; Job: swap NAME.COM and NAME.OLD, by
; way of NAME.NEW.

putOld:
  call marked
  ret z
  ld hl,NewType
  call delSys
  ld hl,0
  ld de,NewType
  call rename
  call present
  ld de,StopMsg
  jp nz,fail
  ld hl,OldType
  ld de,0
  call rename
  jr z,.back     ; undo the first
  ld hl,NewType
  ld de,OldType
  jp rename      ; the other way

.back:
  ld hl,NewType
  ld de,0
  call rename
  ld de,StopMsg
  jp fail

; Job: delete a build here and its .TBG.

delHere:
  xor a
  ld de,FcbA
  call ownName
  ld c,19
  call BDOS
  xor a
  ld de,FcbA
  ld hl,TbgType
  jr delType

; Delete the file on C: with the type at
; HL.

delSys:
  ld a,SYSDRV
  ld de,FcbA

delType:
  call typeName
  ld c,19
  jp BDOS

; NZ: this file is marked.

marked:
  ld hl,(Flag)
  ld a,(hl)
  or a
  ret

; NZ: C: has the program.

present:
  ld a,SYSDRV
  ld de,FcbA
  call ownName

; Open FCB DE. Z: no file.

open:
  ld c,15
  call BDOS
  inc a
  ret

; Rename the file on C: from the type at
; HL to the type at DE, 0 its own. Z: it
; failed.

rename:
  push de
  ld a,SYSDRV
  ld de,FcbA
  call typeName
  pop hl
  xor a
  ld de,FcbA+16
  call typeName
  ld de,FcbA
  ld c,23
  call BDOS
  inc a
  ret

; This file on drive A in FCB DE with
; its own type, or the type at HL if it
; is not 0. Keeps DE.

ownName:
  ld hl,0

typeName:
  push de
  push hl
  ld (de),a      ; the drive
  inc de
  ld hl,(Entry)
  ld bc,11
  ldir
  ld b,24        ; the rest is zero
  xor a

.clear:
  ld (de),a
  inc de
  djnz .clear
  pop hl
  pop de
  ld a,h
  or l
  ret z
  push de
  push hl
  ld hl,9        ; the type's place
  add hl,de
  ex de,hl
  pop hl
  ld bc,3
  ldir
  pop de
  ret

; Z: files FcbA and FcbB, not yet open,
; hold the same records.

same:
  ld de,FcbA
  call open
  jr z,.differ
  ld de,FcbB
  call open
  jr z,.differ

.next:
  ld hl,BufA
  ld de,FcbA
  call read
  push af        ; A's result
  ld hl,BufB
  ld de,FcbB
  call read
  pop bc
  cp b           ; both the same?
  ret nz
  or a
  jr nz,.end
  ld hl,BufA
  ld de,BufB
  ld b,128

.byte:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz .byte
  jr .next

.end:
  dec a          ; Z: both at the end
  ret

.differ:
  or 1
  ret

; The next record of FCB DE to HL. NZ:
; none, A = 1 at the end.

read:
  push de
  ex de,hl
  ld c,26        ; the DMA address
  call BDOS
  pop de
  ld c,20
  call BDOS
  or a
  ret

; Ask DE and return only for Enter
; pressed after it. First every key must
; be up and none may arrive for a while,
; so that a held or early Enter can't
; answer. Esc and Ctrl+C cancel.

ask:
  call say
  ld de,Hint
  call say
  ld c,TN_INFO
  call TEC_SVC
  ld a,b         ; serial has none
  and HWBMTX
  ld (Matrix),a
  ld a,b
  and HWBLCD+HWBGLCD+HWBVDC
  ld hl,SERWAIT
  jr z,.wait
  ld hl,KEYWAIT

.wait:
  ld (Quiet),hl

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
  or (hl)        ; any key down
  inc hl
  djnz .row
  jr nz,.start   ; a key is down

.count:
  dec de
  ld a,d
  or e
  jr nz,.quiet

.enter:
  call key
  cp CR
  jr nz,.enter
  ld de,Wait
  jr say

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
  ld de,NoMsg

; Print DE and end with FF00h.

fail:
  call say
  ld de,$FF00
  ld c,108
  call BDOS
  jp 0

; Print this file's name.

putName:
  ld hl,(Entry)
  ld b,8
  call .part     ; the name
  ld a,'.'
  call .char
  ld b,3

.part:
  ld a,(hl)
  inc hl
  cp ' '
  call nz,.char  ; no padding
  djnz .part
  ret

.char:
  push hl
  push bc
  ld e,a
  ld c,2
  call BDOS
  pop bc
  pop hl
  ret

; Print the message at DE, to its $.

say:
  ld c,9
  jp BDOS

Use:      DB    "SETUP /I, /R or /C$"
OnC:      DB    "Not from C:$"
NewMsg:   DB    " new"
Crlf:     DB    CR,LF,"$"
SameMsg:  DB    " same",CR,LF,"$"
NoneMsg:  DB    "Nothing to change$"
InstQ:    DB    "Install on C:?$"
BackQ:    DB    "Swap with .OLD?$"
Hint:     DB    CR,LF
          DB    "Enter: yes  Esc: no$"
Wait:     DB    CR,LF
          DB    "Please wait",CR,LF,"$"
NoMsg:    DB    CR,LF,"Cancelled$"
DoneMsg:  DB    "Installed",CR,LF
          DB    "REVERT goes back$"
BackMsg:  DB    "Swapped$"
GoneMsg:  DB    "Builds deleted$"
KeptMsg:  DB    "Copy failed",CR,LF
          DB    "Old programs kept$"
StopMsg:  DB    "Rename failed",CR,LF
          DB    "See README.TXT$"
SetName:  DB    "SETUP   COM"
NewType:  DB    "NEW"
OldType:  DB    "OLD"
TbgType:  DB    "TBG"
Files:

%INCLUDE "files.inc"

; Workspace. An FCB has room for the new
; name of a rename.

Flags     EQU   $
Job       EQU   Flags+32
Entry     EQU   Job+2
Flag      EQU   Entry+2
Count     EQU   Flag+2
Quiet     EQU   Count+1
Matrix    EQU   Quiet+2
Keys      EQU   Matrix+1
FcbA      EQU   Keys+8
FcbB      EQU   FcbA+52
BufA      EQU   FcbB+52
BufB      EQU   BufA+128
Top       EQU   BufB+256
