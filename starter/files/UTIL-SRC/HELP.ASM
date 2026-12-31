; HELP reads SYSTEM's text into the TPA.
; Each # starts a topic at column one.
; Lines wrap once, after loading, to the
; console width. HEAD then marks topics,
; so a wrapped # stays body text.
; Top points to the selected menu entry
; or the first visible line of a topic.

%INCLUDE "../src/abi.inc"
%INCLUDE "../src/shell.inc"

BDOS      EQU   5
TAIL      EQU   $80
LF        EQU   10
CR        EQU   13
ESC       EQU   27
HEAD      EQU   1

  ORG $0100

start:
; Saved cards can still run HELP /S
; before their own startup commands.

  ld hl,(TAIL)
  ld de,$2003    ; length and space
  or a
  sbc hl,de
  jr nz,listing
  ld hl,(TAIL+2)
  ld de,$532F    ; /S
  sbc hl,de
  jr nz,listing
  ld de,Hint
  ld c,9
  jp BDOS

Hint:     DB    "Type HELP",CR,LF,"$"

listing:
  ld c,TN_INFO
  call TEC_SVC
  ld a,h         ; H rows, L columns
  or a
  jr nz,.size
  ld hl,$1850    ; serial, 24 by 80

.size:
  ld (Width),hl  ; and Rows
  ld a,(SH_SYS)  ; SYSTEM drive
  ld (File),a
  ld c,15
  call fileOp
  inc a
  jp z,noText
  ld hl,Text

; Leave room for a record and a final
; zero below the current BDOS entry.

.read:
  ld de,(6)
  push hl
  ld bc,128
  add hl,bc
  or a
  sbc hl,de
  pop hl
  jp nc,tooBig
  push hl
  ex de,hl
  ld c,26
  call BDOS      ; DMA at next record
  ld c,20
  call fileOp
  pop hl
  dec a
  jr z,.end      ; end of records
  inc a
  jp nz,noText
  ld b,128

.scan:
  ld a,(hl)
  or a
  jr z,.end
  cp $1A
  jr z,.end
  inc hl
  djnz .scan
  jr .read

.end:
  ld (hl),0

; Wrap each source line in place. HL is
; the character, B the columns left plus
; one and DE the last break, or zero.

reflow:
  ld hl,Text

.source:
  ld a,(hl)
  cp '#'
  jr nz,.wrap
  ld (hl),HEAD

.wrap:
  ld a,(Width)
  ld b,a
  inc b
  ld de,0

.fit:
  ld a,(hl)
  cp ' '
  jr z,.space
  jr nc,.count
  cp HEAD        ; one column, as the
  jr z,.count    ; menu's marker is

; Any other control ends the visible
; text. Go to the next source line.

.tail:
  ld a,(hl)
  or a
  jr z,.ready
  inc hl
  cp LF
  jr z,.source
  jr .tail

; Break at the first space of a run, but
; never within an indent.

.space:
  dec hl
  ld a,(hl)
  inc hl
  cp ' '+1
  jr c,.count
  ld d,h
  ld e,l

.count:
  inc hl
  djnz .fit
  dec hl         ; first past the edge
  ld a,d
  or e
  jr z,.split

; CR hides the run and LF replaces its
; last space. Trailing spaces need no
; new row.

  ex de,hl
  ld (hl),CR

.trim:
  inc hl
  ld a,(hl)
  cp ' '
  jr z,.trim
  jr c,.tail
  dec hl
  ld (hl),LF
  inc hl
  jr .wrap

; Split a long word: insert LF and move
; the rest up one byte, below BDOS.

.split:
  push hl
  ld e,LF

.shift:
  ld a,(hl)
  ld (hl),e
  ld e,a
  inc hl
  or a
  jr nz,.shift
  ld de,(6)
  sbc hl,de      ; OR cleared carry
  add hl,de      ; same carry
  pop de
  jp nc,tooBig
  ld (hl),a      ; final zero
  ex de,hl
  inc hl
  jr .wrap

.ready:
  ld hl,Text
  call header
  jp c,noText
  ld de,TAIL+1   ; command tail
  ld a,(TAIL)
  ld b,a

.skip:
  ld a,b
  or a
  jr z,menu
  ld a,(de)
  cp ' '
  jr nz,.try
  inc de
  dec b
  jr .skip

; Match the first word after HEAD with
; the upper-case tail, in full.

.try:
  push hl
  push de
  push bc
  inc hl

.match:
  ld a,(de)
  cp (hl)
  jr nz,.miss
  inc hl
  inc de
  djnz .match
  ld a,(hl)
  cp ' '+1
  jr c,.found

.miss:
  pop bc
  pop de
  pop hl
  call next
  jr nc,.try
  ld de,Unknown
  jp error

.found:
  pop bc
  pop de
  pop hl
  jr open

; In the menu, the first row is the
; selection. Keep it across a visit.

menu:
  xor a
  ld (Inside),a
  ld (Choice),hl

draw:
  ld (Top),hl
  call paint

key:
  call poll
  jr z,key
  cp ESC
  jr z,escape
  cp CR
  jr nz,key
  ld a,(Inside)
  or a
  jr nz,key
  ld hl,(Top)
  ld (Choice),hl

open:
  ld a,1
  ld (Inside),a
  ld (First),hl
  jr draw

escape:
  call suffix
  jr nz,arrow
  ld a,(Inside)
  or a
  ret z          ; leave the menu
  ld hl,(Choice)
  ld a,h
  or l
  ret z          ; direct lookup
  jr menu

; CSI A/B, CSI 1;5 A/B or F10, CSI 21~,
; which leaves HELP. A standalone Esc
; waits up to 256 direct polls.

arrow:
  cp '['
  jr nz,key
  call suffix
  ld b,1
  cp '2'
  jr z,.f10
  cp '1'
  jr nz,.move
  call suffix
  cp ';'
  jr nz,key
  call suffix
  cp '5'
  jr nz,key
  call suffix
  ld hl,Rows
  ld b,(hl)

  jr .move

.f10:
  call suffix
  cp '1'
  jr nz,key
  call suffix
  cp '~'
  jr nz,key
  ret            ; leave HELP

.move:
  ld hl,(Top)
  cp 'A'
  jr z,.up
  cp 'B'
  jr nz,key

.down:
  push hl
  call next
  jr c,.limit
  pop de
  djnz .down
  jp draw

.up:
  push hl
  call prev
  jr c,.limit
  pop de
  djnz .up
  jp draw

.limit:
  pop hl         ; last valid row
  jp draw

; NC gives the next visible line. Stop
; a topic at the following heading.

next:
  ld a,(hl)
  or a
  scf
  ret z
  inc hl
  cp LF
  jr nz,next
  ld a,(Inside)
  or a
  jr z,header
  ld a,(hl)
  or a
  scf
  ret z
  cp HEAD
  scf
  ret z
  or a
  ret

header:
  ld a,(hl)
  cp HEAD
  jr nz,next
  ret

; Back to the preceding line, skipping
; body text in the menu. A sentinel LF
; precedes the file.

prev:
  ld de,(First)
  ld a,(Inside)
  or a
  jr nz,.check
  ld de,Text

.check:
  or a
  sbc hl,de
  add hl,de
  scf
  ret z
  dec hl         ; preceding LF

.back:
  dec hl
  ld a,(hl)
  cp LF
  jr nz,.back
  inc hl
  ld a,(Inside)
  or a
  ret nz
  ld a,(hl)
  cp HEAD
  jr nz,prev
  ret

; Redraw without a final line feed.

paint:
  ld de,Clear
  ld c,9
  call BDOS
  ld hl,(Top)
  ld a,(Rows)
  ld b,a
  ld c,'>'

.row:
  push hl
  ld a,(Inside)
  or a
  jr nz,.line
  ld e,c
  call put
  ld c,' '

.line:
  ld a,(hl)
  cp HEAD
  jr nz,.char
  inc hl

.char:
  ld a,(hl)
  cp ' '
  jr c,.done
  ld e,a
  call put
  inc hl
  jr .char

.done:
  pop hl
  dec b
  ret z
  call next
  ret c
  ld e,CR
  call put
  ld e,LF
  call put
  jr .row

put:
  push bc
  push hl
  ld c,2
  call BDOS
  pop hl
  pop bc
  ret

suffix:
  ld b,0

.wait:
  push bc
  call poll
  pop bc
  ret nz
  djnz .wait
  ret

poll:
  ld e,$FF
  ld c,6
  call BDOS
  or a
  ret

fileOp:
  ld de,File
  jp BDOS

noText:
  ld de,Missing
  jr error

tooBig:
  ld de,Large

error:
  ld c,9
  call BDOS
  ld de,$FF00
  ld c,108
  jp BDOS

Missing:  DB    "Cannot read HELP.TXT$"
Large:    DB    "HELP.TXT too large$"
Unknown:  DB    "Topic not found$"
Clear:    DB    ESC,"[H",ESC,"[2J$"
Width:    DB    0
Rows:     DB    0          ; after Width
Inside:   DB    0
Choice:   DW    0
First:    DW    0
Top:      DW    0
File:     DB    0,"HELP    TXT"
          DS    24
          DB    LF
Text:
