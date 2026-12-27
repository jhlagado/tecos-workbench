; SETUP.COM puts this volume's builds on
; C: and keeps the files they replace.
;
; SETUP /I installs, as INSTALL does
; SETUP /R goes back, as REVERT does
; SETUP /C deletes the builds, as CLEAN
;
; FILES.INC lists the programs. On C:
; each has up to four names:
;
; NAME.COM  the one in use
; NAME.OLD  the one before it
; NAME.NEW  a copy of a build, not yet
;           checked or in use
; NAME.SWP  the one before it, while
;           REVERT swaps the two
;
; A single directory entry per file
; keeps each rename to one write. Each
; step is one rename or delete,
; and it's on the card before the next.
; A cut at any point leaves each program
; whole under one of the other names, or
; only a copy to delete. The next run
; asks before finishing a swap.

%INCLUDE "../../src/abi.inc"
  ORG $0100

BDOS      EQU   5
CR        EQU   13
LF        EQU   10
ESC       EQU   27
SYSDRV    EQU   3
LDRIVE    EQU   $0050 ; ROM loader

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
  ld hl,CardMsg
  call onFail
  xor a
  ld (Seen),a
  ld (Count),a
  ld hl,Flags
  ld b,32

.none:
  ld (hl),a      ; no marks yet
  inc hl
  djnz .none
  ld c,25        ; the drive we're on
  call BDOS
  cp SYSDRV-1
  ld de,NotC
  jp z,fail      ; that is SYSTEM
  inc a          ; A: is 1
  ld b,a
  ld a,(LDRIVE)
  or a           ; 0 means current
  jr z,.home
  cp b
  ld de,Away
  jp nz,fail

.home:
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
  call resume
  ld hl,changed
  ld de,InstQ
  call choose    ; list and ask
  ld hl,KeptMsg
  call onFail
  ld hl,copyNew
  call each
  ld hl,StopMsg
  call onFail
  ld hl,putNew
  call each
  ld de,DoneMsg
  jr finish

; Swap each program with its NAME.OLD.
; A run that finds a swap cut short only
; finishes it.

revert:
  call resume
  ld de,BackMsg
  jr nz,finish
  ld hl,hasOld
  ld de,BackQ
  call choose
  ld hl,StopMsg
  call onFail
  ld a,1
  ld (Broken),a  ; keep swap markers
  call exchange
  ld de,BackMsg

finish:
  call say
  jp 0

; Delete the builds, their .TBG files
; and SETUP itself.

clean:
  ld (Broken),a  ; C: needs no repair
  ld hl,DelMsg
  call onFail
  ld hl,delHere
  call each
  ld hl,SetName
  ld (Entry),hl
  call delHere
  ld de,GoneMsg
  jr finish

; Finish a swap or an install that was
; cut short. NZ: it was a swap.

resume:
  ld a,1
  ld (Broken),a  ; no repair on error
  ld de,BufA
  ld c,26        ; directory searches
  call BDOS
  ld hl,check
  call each      ; before any repair
  ld hl,StopMsg
  call onFail
  ld hl,pending
  call each
  ld a,(Seen)
  or a
  jr z,.mend
  ld de,ResumeQ
  call confirm   ; .SWP may be foreign
  call exchange

.mend:
  xor a
  ld (Broken),a
  ld hl,mend
  call each
  ld hl,CardMsg
  call onFail
  ld a,(Seen)
  or a
  ret

; Mark files with the job at HL, list
; them, then ask the question at DE.
; Four names and the question fill a
; 20 x 4 display, so it waits after each
; four if there are more.

choose:
  push de
  push hl
  ld de,Checking
  call say
  pop hl
  call each
  ld a,(Count)
  or a
  ld de,NoneMsg
  jp z,fail
  pop de

confirm:
  push de
  xor a
  ld (Shown),a
  ld hl,list
  call each
  ld a,(Shown)
  rra
  ld de,Crlf
  call c,say     ; end a short row
  pop de
  call ask
  ld de,Wait
  jp say

; Job: list a marked file.

list:
  call marked
  ret z
  ld hl,Shown
  ld a,(hl)
  inc (hl)
  or a
  jr z,.name     ; the first
  and 3
  jr nz,.name
  ld de,More     ; four are on show
  call ask
  ld de,Crlf
  call say

.name:
  call putName
  ld a,(Shown)
  rra
  ld de,Crlf
  jp nc,say      ; two to a row
  ld a,' '
  jp putChar

; Print this message at HL if a step
; fails.

onFail:
  ld (Trouble),hl
  ret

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
; from C:'s, and count those that don't.

changed:
  xor a
  ld de,FcbA
  call ownName
  call open
  jr z,noMark    ; not built
  ld a,SYSDRV
  ld de,FcbB
  call ownName
  xor a
  ld de,FcbA
  call ownName
  call same      ; against C:'s
  jr nz,mark
  ld hl,SameNum
  inc (hl)

noMark:
  xor a
  jr setMark

; Check every name on C: and, for
; INSTALL, the local build as well.

check:
  ld hl,0
  call locked
  ld hl,OldType
  call locked
  ld hl,NewType
  call locked
  ld hl,SwpType
  call locked
  ld a,($83)
  cp 'I'
  ret nz
  xor a
  ld de,FcbA
  call ownName
  jp single

mark:
  ld hl,Count
  inc (hl)       ; one more
  ld a,1

setMark:
  ld hl,(Flag)
  ld (hl),a      ; 0 skips it
  ret

; Job: mark a program with a .OLD.

hasOld:
  ld hl,OldType
  call onC
  jr z,noMark
  jr mark

; A rename writes each directory entry
; separately. Search for every extent,
; including those past the first 32 KiB
; on both card formats. Reject a second
; entry or a stranded higher extent.

locked:
  ld a,SYSDRV
  ld de,FcbA
  call typeName

single:
  ld a,'?'
  ld (FcbA+12),a ; all extents
  ld c,17        ; search first
  call file
  ret z          ; absent
  dec a          ; slot 0 to 3
  rrca
  rrca
  rrca           ; times 32
  ld e,a
  ld d,0
  ld hl,BufA+9
  add hl,de
  ld a,(FcbA)
  or a           ; local may be locked
  jr z,.extent
  bit 7,(hl)
  jr z,.extent
  call putFcb
  ld de,LockMsg
  jp fail

.extent:
  ld de,3
  add hl,de      ; EX
  ld a,(hl)
  and $1E        ; only 0 or 1
  jr nz,.large
  inc hl
  inc hl         ; S2
  ld a,(hl)
  and $3F
  jr nz,.large
  ld c,18        ; search next
  call file
  ret z

.large:
  call putFcb
  ld de,SizeMsg
  jp fail

; Job: copy a marked build to C:NAME.NEW
; and compare the two.

copyNew:
  call marked
  ret z
  ld hl,NewType
  call delSys    ; a stray one
  call pair      ; fresh FCBs
  call open
  jp z,broke
  ld de,FcbB
  ld c,22        ; make
  call file
  jr z,.full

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
  inc a
  jp z,broke     ; FFh: an error

.full:
  ld hl,FullMsg
  call onFail
  jp broke

.end:
  ld de,FcbB
  ld c,16
  call file      ; close
  jp z,broke
  call flush
  call pair
  call same
  ret z
  jp broke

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
  ld hl,NewType
  call onC       ; before OLD goes
  jp z,broke
  call present
  jr z,.in       ; nothing to keep
  ld hl,OldType
  call delSys
  ld hl,0
  ld de,OldType
  call rename

.in:
  ld hl,NewType

; The type at HL becomes the one in use.

toOwn:
  ld de,0
  jp rename

; Stage the whole set before swapping.

exchange:
  ld hl,stage
  call each
  ld hl,swap
  jp each

; Job: a marked NAME.OLD becomes
; NAME.SWP. All do before any is
; swapped.

stage:
  call marked
  ret z
  cp 2           ; already .SWP
  ret z
  ld hl,OldType
  ld de,SwpType
  jp rename

; Job: find swaps cut short. REVERT
; works in the list's order, so after a
; NAME.SWP any NAME.OLD still waits for
; its new name. One before it is done.

pending:
  ld hl,SwpType
  call onC
  jr z,.none
  ld a,1
  ld (Seen),a
  inc a          ; show, skip stage
  jp setMark

.none:
  ld a,(Seen)
  or a
  ret z
  ld hl,OldType
  call onC
  ret z
  ld a,1         ; show and stage
  jp setMark

; Job: swap NAME.COM and a NAME.SWP.

swap:
  call marked
  ret z
  call present
  ld hl,0
  ld de,OldType
  call nz,rename
  ld hl,SwpType
  jr toOwn

; Job: put back a program that has only
; its other names.

mend:
  call present
  ret nz
  ld hl,OldType
  call onC
  ret z
  ld hl,OldType
  call toOwn
  call putName
  ld de,PutBack
  jp say

; Job: delete a build here and its .TBG.

delHere:
  xor a
  ld de,FcbA
  call ownName
  call delete
  xor a
  ld de,FcbA
  ld hl,TbgType
  jr delType

; Delete the file on C: with the type at
; HL, if there is one.

delSys:
  ld a,SYSDRV
  ld de,FcbA

delType:
  call typeName

delete:
  push de
  call open
  pop de
  ret z          ; already absent
  ld c,19
  call file
  jr z,broke
  jr flush

; Rename the file on C: from the type at
; HL to the type at DE, 0 its own. The
; new name must be free. Returns NZ.

rename:
  push de
  ld a,SYSDRV
  ld de,FcbA
  call typeName
  pop hl
  push hl
  ld a,SYSDRV
  ld de,FcbB
  call typeName
  call open
  jr nz,broke
  pop hl
  xor a
  ld de,FcbA+16
  call typeName
  ld de,FcbA
  ld c,23
  call file
  jr z,broke

; Put every write on the card. NZ.

flush:
  ld c,48
  call BDOS
  or a
  jr nz,broke
  inc a
  ret

; Open FCB DE. Z: no file.

open:
  ld c,15

; Call the BDOS for a file. Z: no such
; file, or no room to make it.

file:
  call BDOS
  inc a
  ret nz
  or h           ; the error's code
  ret z

; A step failed. Name its file, put back
; any program left without its name and
; drop the copies, then say so. A second
; failure stops at once.

broke:
  ld sp,Top
  ld hl,Broken
  ld a,(hl)
  ld (hl),1
  or a
  jr nz,.say
  call putFcb
  ld de,Crlf
  call say
  ld hl,mend
  call each
  ld hl,dropNew
  call each

.say:
  ld de,(Trouble)
  jp fail

; NZ: this file is marked.

marked:
  ld hl,(Flag)
  ld a,(hl)
  or a
  ret

; NZ: C: has the program, or its file
; with the type at HL.

present:
  ld hl,0

onC:
  ld a,SYSDRV
  ld de,FcbA
  call typeName
  jr open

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
; there is none.

read:
  push de
  ex de,hl
  ld c,26        ; the DMA address
  call BDOS
  pop de
  ld c,20
  call BDOS
  or a
  ret z
  inc a
  jp z,broke     ; FFh: an error
  dec a
  ret

; Ask DE and return only for Enter
; pressed after it. First every key must
; be up and none may arrive for a while,
; so that a held or early Enter can't
; answer. Esc and Ctrl+C cancel.

ask:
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
  ret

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

; Print the name in FcbA or this file's.

putFcb:
  ld hl,FcbA+1
  jr putHL

putName:
  ld hl,(Entry)

putHL:
  ld b,8
  call .part     ; the name
  ld a,'.'
  call putChar
  ld b,3

.part:
  ld a,(hl)
  and $7F        ; no attribute
  inc hl
  cp ' '
  call nz,putChar
  djnz .part
  ret

putChar:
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
NotC:     DB    "Not from C:$"
Away:     DB    "Use CD to go to",CR,LF
          DB    "SETUP's volume$"
Checking: DB    "Checking"
Crlf:     DB    CR,LF,"$"
NoneMsg:  DB    "Nothing to change$"
More:     DB    "Enter: more Esc: no$"
InstQ:    DB    "Install? ("
SameNum:  DB    "0 same)",CR,LF
          DB    "Enter: yes  Esc: no$"
ResumeQ:  DB    "Finish .SWP revert?",CR,LF
          DB    "Enter: yes  Esc: no$"
BackQ:    DB    "Swap with .OLD?",CR,LF
          DB    "Enter: yes  Esc: no$"
Wait:     DB    CR,LF
          DB    "Please wait",CR,LF,"$"
NoMsg:    DB    CR,LF,"Cancelled$"
DoneMsg:  DB    "Installed",CR,LF
          DB    "REVERT goes back$"
BackMsg:  DB    "Swapped$"
PutBack:  DB    " put back",CR,LF,"$"
GoneMsg:  DB    "Builds deleted$"
SizeMsg:  DB    CR,LF,"One entry only",CR,LF
          DB    "32 KiB maximum$"
LockMsg:  DB    CR,LF
          DB    "is read-only",CR,LF
          DB    "Nothing changed$"
CardMsg:  DB    "Card error$"
KeptMsg:  DB    "Copy failed",CR,LF
          DB    "Old programs kept$"
FullMsg:  DB    "C: is full",CR,LF
          DB    "Old programs kept$"
StopMsg:  DB    "Rename failed",CR,LF
          DB    "See README.TXT$"
DelMsg:   DB    "Delete failed$"
SetName:  DB    "SETUP   COM"
NewType:  DB    "NEW"
OldType:  DB    "OLD"
SwpType:  DB    "SWP"
TbgType:  DB    "TBG"
Files:

%INCLUDE "files.inc"

; Workspace follows the image. An FCB
; has room for the new name of a rename.

Flags     EQU   $
Job       EQU   Flags+32
Entry     EQU   Job+2
Flag      EQU   Entry+2
Trouble   EQU   Flag+2
Count     EQU   Trouble+2
Shown     EQU   Count+1
Seen      EQU   Shown+1
Broken    EQU   Seen+1
Quiet     EQU   Broken+1
Matrix    EQU   Quiet+2
Keys      EQU   Matrix+1
FcbA      EQU   Keys+8
FcbB      EQU   FcbA+52
BufA      EQU   FcbB+52
BufB      EQU   BufA+128
Top       EQU   BufB+256
