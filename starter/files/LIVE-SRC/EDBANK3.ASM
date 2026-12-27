  DS ov2+13*256-$

ov3:
  DB 'D',4,0,1
  DW 0,0,0,0
  DB 0,0,0
  DW 0
  DB "LIVEOV3 "

ov3I:
  ld hl,0

ov3R:
  xor a
  ret
  DS 2

ov3B:
%INCLUDE "e3lcd.asm"
%INCLUDE "e3clip.asm"

; Keep the error on row 3. Row 1 names
; the project whose edits would go, or
; row 0 when the fault is on row 1,
; below its label.

vwFault:
  call vwDraw
  ld hl,SESSION+92
  ld de,AskLine+8
  ld bc,8
  ldir
  ld hl,(VwSel)  ; the top line
  call vwRows
  dec a          ; 1 row to 1, 2 to 0
  xor 1
  ld b,a
  ld c,TN_LCD
  ld hl,AskLine
  jp TEC_SVC

AskLine:  DB    "Project             "

; B key, C modifiers. NZ gives the
; command for the Debugger in A.

action:
  ld a,b
  bit 2,c
  jr nz,.function
  bit 0,c        ; Ctrl alone
  jr nz,.none
  ld d,'O'
  sub K_O
  jr z,.yes
  ld d,'X'
  sub K_Q-K_O
  jr z,.yes
  ld d,'W'
  sub K_S-K_Q
  jr z,.yes

.none:
  xor a
  ret

.function:
  ld d,'X'
  sub K_5-5
  jr z,.yes
  sub 5
  jr nz,.none
  ld d,'5'
  bit 1,c
  jr z,.yes
  ld d,'F'

.yes:
  ld a,d
  or a
  ret

; F2 shows or hides addresses and F3
; switches hex and decimal: bits 0 and
; 1 of VwSource, which Code shares.

edView:
  sub K_5-4      ; F2 1, F3 2
  ld hl,VwSource
  xor (hl)
  ld (hl),a
  xor a
  ld (VwHoff),a
  ld a,b
  cp K_5-2       ; F3 says which.
  ret nz
  bit 1,(hl)
  ld hl,HexMsg
  jr z,.say
  ld hl,DecMsg

.say:
  jp msgStr

; Ctrl+Left and Ctrl+Right in an edit.

lineEnd:
  ld a,b
  sub K_LEFT
  jr z,.end
  dec a
  ret nz
  ld a,(EdLen)

.end:
  ld (EdCur),a
  jp edScroll

fitSel:          ; The selection inside
  ld hl,(VwSel)  ; the lines, at or
                 ; below
  call cpLines
  jr c,.top
  ld (VwSel),de

; Walk back to the old top or the
; first line that cannot fit. B is
; the remaining LCD row count.

.top:
  ld hl,(VwSel)
  ld b,VWHIGH

.fitRow:
  push hl
  push bc
  call vwRows
  pop bc
  pop hl
  ld c,a
  ld a,b
  sub c
  jr c,.below
  ld b,a
  ld de,(VwTop)
  or a
  sbc hl,de
  ret z          ; old top fits
  add hl,de      ; carry above top
  jr c,.setTop
  dec hl
  jr .fitRow

.below:
  inc hl

.setTop:
  ld (VwTop),hl
  ret

; Last: Find's workspace follows it.

%INCLUDE "e3find.asm"

ov3E:
  DS 31-((ov3E-ov3B+7)&31)
  DB "LIVE",1,3
  DW ov3E-ov3B

ov3X:
