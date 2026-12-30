; VOL.COM lists, inspects, creates,
; renames and deletes the volumes on
; the card. README.md has the commands.

%INCLUDE "../../src/abi.inc"
%INCLUDE "../../src/shell.inc"
          ORG   $0100
BDOS      EQU   5
CR        EQU   13
LF        EQU   10
ESC       EQU   27

; Polls with no key before Enter counts,
; about 0.1 s at the matrix and 1 s at a
; terminal, past its repeat delay.

KEYWAIT   EQU   60
SERWAIT   EQU   450

start:
  ld hl,(6)      ; the TPA's end
  ld de,Top
  or a
  sbc hl,de
  ld de,LowMem
  jp c,fail
  ld sp,Top
  ld hl,(ABITAB)
  ld de,$4E54    ; TN
  or a
  sbc hl,de
  jr nz,.old
  ld hl,(ABITAB+2)
  ld de,$0641    ; A, major 6
  sbc hl,de
  jr nz,.old
  ld a,(ABIMIN)
  cp 14          ; TN_BLOCK
  jr nc,.ready

.old:
  ld de,OldRom
  jp fail

.ready:
  ld hl,Lba      ; clear workspace
  ld de,Lba+1
  ld bc,Span
  ld (hl),0
  ldir
  ld e,$FF
  ld c,45        ; return errors
  call BDOS
  ld c,48        ; flush all writes
  call BDOS
  or a
  jp nz,wrErr
  ld c,TN_INFO
  call TEC_SVC
  ld a,b
  and HWBMTX
  ld (Matrix),a
  ld a,b
  and HWBLCD+HWBGLCD+HWBVDC
  ld hl,SERWAIT
  jr z,.wait
  ld hl,KEYWAIT

.wait:
  ld (Quiet),hl
  call loadTab
  ld hl,$80      ; the command tail
  ld e,(hl)
  ld d,0
  inc hl
  push hl
  add hl,de
  ld (hl),0      ; end it with zero
  pop hl
  call skip
  jp z,list
  cp '/'
  jp nz,info
  inc hl
  ld a,(hl)      ; the option
  inc hl
  and $DF        ; in upper case
  ld b,a
  ld a,(hl)
  cp ' '
  jr nz,usage
  ld a,b
  cp 'N'
  jp z,create
  cp 'R'
  jp z,rename
  cp 'D'
  jp z,delete

usage:
  ld de,Use
  jr fail

; Skip spaces at HL. Return A = the next
; byte, Z at the end of the tail.

skip:
  ld a,(hl)
  or a
  ret z
  cp ' '+1
  jr nc,.word
  inc hl
  jr skip

.word:
  or a           ; NZ
  ret

; Refuse anything after the operands.

atEnd:
  call skip
  ret z
  jr usage

; Read the name at HL into DE, folded to
; upper case and padded to 11 bytes. One
; that is too long or holds a byte no
; label may have is refused.

getName:
  call skip
  jr z,usage
  cp '/'         ; an option
  jr z,badName
  ld b,12        ; the room left, + 1

.char:
  ld a,(hl)
  cp ' '+1
  jr c,.pad      ; the name's end
  dec b
  jr z,badName   ; too long
  cp $7F
  jr nc,badName  ; not ASCII
  cp ':'         ; a drive
  jr z,badName
  cp '?'         ; asking for help
  jr z,usage
  cp 'a'
  jr c,.put
  cp 'z'+1
  jr nc,.put
  sub 32

.put:
  ld (de),a
  inc de
  inc hl
  jr .char

.pad:
  dec b
  ret z
  ld a,' '
  ld (de),a
  inc de
  jr .pad

badName:
  ld de,BadMsg

; Print the reason at DE and leave with
; an error code. The warm boot starts
; the prompt on a new row.

fail:
  call say

failed:
  ld de,$FF00    ; the failure code
  jr exit

done:
  ld de,0

exit:
  ld c,108
  call BDOS
  jp 0

; Only a standalone command at the
; local prompt may wait in VIEW.

list:
  ld a,(ABIMIN)
  cp 15
  jp c,printed
  ld a,(SH_SOPEN)
  ld hl,SH_NEXT+1
  or (hl)
  jp nz,printed
  ld hl,SH_STATE
  bit 1,(hl)     ; BDOS 47
  jp nz,printed
  ld hl,SH_LINE

.skip:
  ld a,(hl)
  inc hl
  cp ' '
  jr z,.skip
  cp 9
  jr z,.skip
  dec hl
  ld de,(SH_RUN)
  or a
  sbc hl,de
  jp nz,printed
  ld c,TN_INFO
  call TEC_SVC
  ld a,b
  and HWBVDC+HWBCLM
  cp HWBVDC+HWBCLM
  jp z,printed
  ld a,h
  or a
  jp z,printed
  ld hl,(6)
  ld de,ViewEnd
  or a
  sbc hl,de
  jp c,printed
  ld de,Top
  xor a

.load:
  push de        ; next row
  ld e,a
  ld hl,Desc
  ld c,TN_DESC
  push de
  call TEC_SVC
  pop de
  ld a,e
  pop de
  jr c,.error
  push af
  ld a,' '
  ld hl,Label
  ld bc,11
  ldir
  ld (de),a      ; gap before drive
  inc de
  ld a,(Desc+14)
  inc a          ; FFh means unmounted
  ld hl,$2020    ; two spaces
  jr z,.drive
  add a,'A'-1
  ld l,a
  ld h,':'

.drive:
  ld a,l
  ld (de),a
  inc de
  ld a,h
  ld (de),a
  inc de
  ld a,(Desc+9)
  rrca
  rrca
  rrca
  add a,'0'
  ld (SizeMsg+1),a
  ld hl,SizeMsg
  ld bc,5
  ldir
  ld a,10
  ld (de),a
  inc de
  pop af
  inc a
  ld hl,Old+14
  cp (hl)
  jr z,.loaded
  cp 127
  jr c,.load


.error:
  jp rdErr

.loaded:
  ld hl,Top
  ld b,0         ; no mount action
  ld c,TN_VIEW
  call TEC_SVC
  ld c,TN_FRESH
  call TEC_SVC
  jp done

SizeMsg:  DB    " 0 MB"

; Serial, batch and older ROMs.

printed:
  xor a

.next:
  ld (Index),a
  call describe
  call volRow
  ld a,(Index)
  inc a
  ld hl,Old+14   ; the volume count
  cp (hl)
  jp z,done
  push af
  call crlf
  pop af
  jr .next

; One volume, with its directory read
; from the card, so any volume will do.

info:
  ld de,Name
  call getName
  call atEnd
  call known
  call volRow
  call crlf
  call scan
  ld de,FileMsg
  call say
  ld hl,(Files)
  call number
  ld de,UsedMsg
  call say
  ld hl,(Blocks)
  add hl,hl      ; 4 KiB each
  add hl,hl
  push hl
  call kbytes
  ld de,FreeMsg
  call say
  ld hl,(Desc+8)    ; its blocks
  srl h          ; to KiB
  rr l
  ld de,16       ; the directory
  or a
  sbc hl,de
  pop de
  sbc hl,de
  call kbytes
  jp done

; VOL /N NAME [2 or 8]

create:
  ld de,Name
  call getName
  call skip
  ld de,$1003    ; 4096 blocks, G2M
  jr z,.size
  cp '2'
  jr z,.last
  cp '8'
  jp nz,usage
  ld de,$4004    ; 16384 blocks, G8M

.last:
  inc hl
  ld a,(hl)      ; refuse 88
  cp ' '+1
  jp nc,usage
  call atEnd

.size:
  ld a,d
  ld (Fresh+9),a    ; length / 256
  ld a,e
  ld (Fresh+12),a
  ld a,$FF       ; on no drive
  ld (Fresh+14),a
  call vacant
  ld a,(Old+9)   ; format 1.0 holds 8
  or a
  ld a,8
  jr z,.most
  ld a,BLOCK0

.most:
  ld hl,Old+14
  cp (hl)
  jr z,noRoom
  jr nc,room

noRoom:
  ld de,FullMsg
  jp fail

room:
  call place
  call lastBlk   ; is the card there?
  ld de,Small
  jp c,fail
  ld de,MakeQ
  call say
  ld hl,Name
  call putName
  call crlf
  ld a,(Fresh+9)
  call putSize
  ld de,MakeQ2
  call say
  call ask
  ld de,Wait
  call say
  call erase
  ld de,Made
  jp commit

; VOL /R OLD NEW. A mounted volume may
; be renamed. The ROM knows it by its
; place on the card and the cold boot
; reloads the prompt's copy of the name.

rename:
  ld de,Name
  call getName
  ld de,Other
  call getName
  call atEnd
  call editable
  push hl        ; its descriptor
  ld de,Name     ; keep OLD in Desc
  ld hl,Other
  ld bc,11
  ldir
  ld hl,Label
  ld de,Other
  ld c,11
  ldir
  call vacant
  ld de,NameQ
  call say
  ld hl,Other
  call putName
  ld de,NameQ2
  call say
  pop de
  ld hl,16       ; the label
  add hl,de
  ex de,hl
  ld hl,Name
  push hl
  ld bc,11
  ldir
  pop hl
  call putName
  call ask
  ld de,Renamed
  jp commit

; VOL /D NAME. The volume must be on no
; drive, now or at power on, and its
; directory must be empty.

delete:
  ld de,Name
  call getName
  call atEnd
  call editable
  push hl
  ld a,(Desc+14)    ; the drive now
  ld de,OnMsg
  cp 3
  jr c,.used
  ld de,14
  add hl,de
  ld a,(hl)      ; the drive at boot
  ld de,BootMsg
  cp 3
  jr c,.used
  ld a,(Old+14)
  cp BLOCK0+1
  jp nc,tooMany
  call scan
  ld a,(Holds)
  or a
  ld de,HasMsg
  jp nz,about
  ld de,DropQ
  call say
  ld hl,Name
  call putName
  call ask
  pop de         ; close the gap, with
  call tailLen   ; the zeros past New
  ld hl,32
  add hl,de
  ldir
  ld hl,New+14
  dec (hl)
  call length
  ld de,Dropped
  jp commit

.used:
  add a,'A'
  ld (OnDrv),a
  ld (BootDrv),a
  jp about

%INCLUDE "voltab.asm"
%INCLUDE "volcard.asm"
%INCLUDE "volsay.asm"
