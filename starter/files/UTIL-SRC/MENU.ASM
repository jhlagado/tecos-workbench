; MENU.COM lists the commands in
; TECOS.MNU and runs one.
; MENU [d:][file] puts d:file in place
; of each $. docs/menu.md explains it.

%INCLUDE "../src/abi.inc"
%INCLUDE "../src/shell.inc"

BDOS      EQU   $0005
CURDSK    EQU   $0004
LDRIVE    EQU   $0050
TAIL      EQU   $0080
CR        EQU   13
LF        EQU   10
TAB       EQU   9
SPACE     EQU   32
EOT       EQU   $1A

; Commander's limits: the text read, the
; label's cells and the command.

TextCap   EQU   1024
LabelMax  EQU   19
CmdMax    EQU   39

  ORG $0100

start:
  ld sp,Stack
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
  cp 16          ; a prepared line
  jr nc,.rom

.old:
  ld de,OldRom
  jp fail

.rom:
  ld c,TN_INFO
  call TEC_SVC
  ld a,h         ; 0 rows: serial
  or a
  ld de,NoDisp
  jp z,fail

; The rest of this line, if any, runs
; when the menu is cancelled. Keep it
; while the preview uses its place.

  ld hl,SH_LEN
  ld de,Saved
  ld bc,SaveLen
  ldir
  ld e,$FF
  ld c,45        ; return disk errors
  call BDOS

; The other set is on this program's own
; drive, as Commander's is.

  ld a,(CURDSK)
  and $0F
  ld (Prompt),a
  ld (Drive),a
  ld b,a
  ld a,(LDRIVE)
  dec a          ; 0: the current one
  jp p,.own
  ld a,b

.own:
  ld (Own),a
  call operand

  ld a,(Drive)
  call load
  jr nc,show
  call other
  call load
  ld de,NoMenu
  jp c,fail

show:
  ld hl,List
  ld de,(ListEnd)
  ld bc,1*256+TN_VIEW
  call TEC_SVC
  jp c,quit
  ld (Mod),a
  ld hl,Text

.line:
  ld a,b
  or c
  jr z,.at
  call nextLn
  dec bc
  jr .line

.at:
  ld a,(hl)
  cp EOT
  jr z,.swap     ; the row past them
  call cmdAt
  jr c,show      ; a heading
  call expand
  jr c,.note
  ld a,(Mod)
  cp 2           ; Ctrl runs it
  jr z,.run
  call edit
  jr z,show      ; Esc or left empty

.run:
  call send      ; returns if too long

; DE: text ending at its $.

.note:
  push de
  ld h,d
  ld l,e

.end:
  ld a,(hl)
  inc hl
  cp '$'
  jr nz,.end
  dec hl
  ex de,hl
  pop hl
  ld bc,TN_VIEW  ; plain text
  call TEC_SVC
  jr show

; A set that has gone leaves this one.

.swap:
  call other
  call load
  jr nc,show
  call other
  call load
  ld de,NoMenu
  jr nc,.note
  jr fail

; Leave the screen clear with the prompt
; on its first row.

quit:
  ld hl,Saved
  ld de,SH_LEN
  ld bc,SaveLen
  ldir
  ld c,TN_FRESH
  call TEC_SVC
  jp 0

fail:
  ld c,9
  call BDOS
  ld de,$FF00
  ld c,108       ; failed
  call BDOS
  jp 0

; A is the drive of the set not shown.
; Z if there is only one.

other:
  ld a,(Shown)
  ld b,a
  ld a,(Own)
  cp b
  ret nz
  ld a,(Drive)
  cp b
  ret

; Take the operand: Drive, and in NameSt
; 0 for no file, 1 for d:file in Name or
; 2 for a name unsafe in a command.

operand:
  ld hl,TAIL
  ld e,(hl)
  ld d,0
  inc hl
  push hl
  add hl,de
  ld (hl),d      ; end the tail
  pop hl
  call skip
  ret z
  inc hl
  ld a,(hl)
  dec hl
  cp ':'
  jr nz,.name
  ld a,(hl)
  sub 'A'
  cp 3
  ld de,NoDrive
  jr nc,fail
  ld (Drive),a

.name:
  ld de,Fcb
  ld c,TN_PARSE
  call TEC_SVC
  ld a,2
  ld (NameSt),a
  ret c
  call skip
  ret nz         ; text after it
  ld hl,Fcb+1
  ld a,(hl)
  cp SPACE
  jr nz,.check
  ld hl,NameSt
  ld (hl),0      ; a drive alone
  ld a,(Fcb+9)
  cp SPACE
  ret z
  ld (hl),2      ; a type alone
  ret

; Refuse a wildcard, a separator and
; anything not printable.

.check:
  ld b,11

.byte:
  ld a,(hl)
  cp SPACE
  ret c
  cp $7F
  ret nc
  cp '?'
  ret z
  cp '!'
  ret z
  cp '&'
  ret z
  cp '$'
  ret z
  inc hl
  djnz .byte

  ld de,Name
  ld a,(Drive)
  add a,'A'
  ld (de),a
  inc de
  ld a,':'
  ld (de),a
  inc de
  ld hl,Fcb+1
  ld b,8
  call field
  ld a,(Fcb+9)
  cp SPACE
  jr z,.end
  ld a,'.'
  ld (de),a
  inc de
  ld hl,Fcb+9
  ld b,3
  call field

.end:
  xor a
  ld (de),a
  inc a
  ld (NameSt),a
  ret

field:
  ld a,(hl)
  cp SPACE
  ret z
  ld (de),a
  inc hl
  inc de
  djnz field
  ret

; HL past spaces. Z at the end.

skip:
  ld a,(hl)
  or a
  ret z
  cp SPACE
  ret nz
  inc hl
  jr skip

; Read drive A's TECOS.MNU and list its
; labels. Carry: none, unreadable or no
; line with a command.

load:
  ld (Shown),a
  inc a
  ld de,Fcb
  ld (de),a
  inc de
  ld hl,FileName
  ld bc,11
  ldir
  xor a
  ld b,24

.zero:
  ld (de),a
  inc de
  djnz .zero
  ld de,Fcb
  ld c,15        ; open
  call BDOS
  inc a
  scf
  ret z
  ld hl,Text
  ld b,TextCap/128

.read:
  push bc
  push hl
  ex de,hl
  ld c,26        ; record goes here
  call BDOS
  ld de,Fcb
  ld c,20
  call BDOS
  pop hl
  pop bc
  or a
  jr nz,.last
  ld de,128
  add hl,de
  djnz .read

; The room is full. Keep whole lines.

  ld bc,TextCap
  dec hl
  ld a,LF
  cpdr
  jr nz,.cut
  inc hl

.cut:
  inc hl
  ld a,1

.last:
  ld (hl),EOT
  dec a          ; 1: the file's end
  scf
  ret nz

  ld hl,Text
  ld de,List
  ld c,0         ; no command yet

.line:
  ld a,(hl)
  cp EOT
  jr z,.listed
  push hl
  call cmdAt
  pop hl
  jr c,.label
  ld c,1

.label:
  ld b,LabelMax

.cell:
  ld a,(hl)
  cp SPACE
  jr c,.eol
  cp '='
  jr z,.eol
  ld (de),a
  inc hl
  inc de
  djnz .cell

.eol:
  ld a,LF
  ld (de),a
  inc de
  call nextLn
  jr .line

; One more row changes to the other set.

.listed:
  push bc
  push de
  call other
  pop de
  jr z,.size
  add a,'A'
  ld (OtherTx+6),a
  ld hl,OtherTx
  ld bc,OtherLen
  ldir

.size:
  ld (ListEnd),de
  pop bc
  ld a,c
  cp 1           ; carry: no command
  ret

; HL past the next LF or at the end.
; Keeps BC and DE.

nextLn:
  ld a,(hl)
  cp EOT
  ret z
  inc hl
  cp LF
  jr nz,nextLn
  ret

; HL: a line. NC with HL at its command.
; Carry if it has none. Keeps BC and DE.

cmdAt:
  ld a,(hl)
  cp SPACE
  ret c
  inc hl
  cp '='
  jr nz,cmdAt

.lead:
  ld a,(hl)
  cp TAB
  jr z,.next
  cp SPACE
  jr nz,cmdEnd   ; check even bad text

.next:
  inc hl
  jr .lead

; Carry only at a command boundary.
; Other controls must reach expand.

cmdEnd:
  cp CR
  jr z,.end
  cp LF
  jr z,.end
  cp EOT

.end:
  scf
  ret z
  or a
  ret

; The command at HL into Cmd, each $ the
; file. Carry with DE the reason.

expand:
  ld de,Cmd
  ld b,CmdMax+1

.next:
  ld a,(hl)
  inc hl
  cp TAB
  jr nz,.test
  ld a,SPACE

.test:
  call cmdEnd
  jr c,.done
  cp SPACE
  jr c,.bad
  cp $7F
  jr nc,.bad
  cp '$'
  jr z,.name
  call put
  jr nc,.next
  ret

.name:
  ld a,(NameSt)
  dec a
  jr nz,.none
  push hl
  ld hl,Name

.copy:
  ld a,(hl)
  inc hl
  or a
  jr z,.back
  call put
  jr nc,.copy

.back:
  pop hl
  jr nc,.next
  ret

.none:
  ld de,NoFile
  inc a          ; 0: no file given
  scf
  ret z
  ld de,BadName
  jr .why

.bad:
  ld de,BadText

.why:
  scf
  ret

.done:
  xor a
  ld (de),a
  ret

put:
  dec b
  jr z,.big
  ld (de),a
  inc de
  or a
  ret

.big:
  ld de,TooBig
  scf
  ret

; Offer Cmd at the prompt of the drive
; it is to run on. Z if left empty.

edit:
  ld a,(Drive)
  ld e,a
  ld c,TN_PRMPT
  call TEC_SVC
  ld e,'>'
  ld c,2
  call BDOS
  ld hl,Cmd
  ld de,SH_LINE
  ld b,0

.put:
  ld a,(hl)
  ld (de),a
  or a
  jr z,.ready
  inc hl
  inc de
  inc b
  jr .put

.ready:
  ld a,b
  ld (SH_LEN),a
  ld a,2         ; cursor at the end
  ld (SH_HIST),a
  ld de,SH_BUF
  ld c,10
  call BDOS
  ld a,(SH_LEN)
  or a
  ret z
  ld c,a
  ld b,0
  ld hl,SH_LINE
  ld de,Cmd
  ldir
  xor a
  ld (de),a
  inc a          ; NZ
  ret

; Give Cmd to the shell. On another
; drive go there first and come back,
; whether or not the command works. DE
; is the reason if it is too long.

send:
  ld de,TAIL
  ld hl,(Prompt)    ; H=Drive
  ld a,l
  cp h
  ld hl,Cmd
  jr z,.copy
  ld a,(Drive)
  call putDrv
  ld a,'!'
  ld (de),a
  inc de

.copy:
  ld a,(hl)
  or a
  jr z,.end
  ld (de),a
  inc hl
  inc e
  jr nz,.copy    ; within page zero

.long:
  ld de,TooBig
  ret

.end:
  ld hl,(Prompt)
  ld a,l
  cp h
  jr z,.zero
  ld a,e
  cp 256-3       ; !d: and the zero
  jr nc,.long
  ld a,'!'
  ld (de),a
  inc de
  ld a,l
  call putDrv

.zero:
  xor a
  ld (de),a
  ld de,Clear
  ld c,9
  call BDOS
  ld c,TN_FRESH
  call TEC_SVC
  ld de,TAIL
  ld c,26
  call BDOS
  ld c,47
  call BDOS
  jp 0

putDrv:
  add a,'A'
  ld (de),a
  inc de
  ld a,':'
  ld (de),a
  inc de
  ret

FileName: DB    "TECOS   MNU"
OtherTx:  DB    "[Menu X:]"
OtherLen  EQU   $-OtherTx
Clear:    DB    27,"[H",27,"[2J$"
OldRom:   DB    "MENU needs a newer"
          DB    " ROM$"
NoDisp:   DB    "MENU needs an LCD,"
          DB    " GLCD or VDP$"
NoMenu:   DB    "No menu found$"
NoDrive:  DB    "No such drive$"
NoFile:   DB    "No file given$"
BadName:  DB    "Bad name$"
BadText:  DB    "Bad command$"
TooBig:   DB    "Too big$"
NameSt:   DB    0

; Not in the file. Keep Prompt and
; Drive together.

Prompt    EQU   $
Drive     EQU   Prompt+1
Own       EQU   Drive+1
Shown     EQU   Own+1
Mod       EQU   Shown+1
ListEnd   EQU   Mod+1
Fcb       EQU   ListEnd+2
Name      EQU   Fcb+36
Cmd       EQU   Name+15
Saved     EQU   Cmd+128
SaveLen   EQU   129
Text      EQU   Saved+SaveLen
List      EQU   Text+TextCap+1
Stack     EQU   List+TextCap+80
