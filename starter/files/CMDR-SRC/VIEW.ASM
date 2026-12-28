; Fit the view to the cursor: its line
; start, column and row. Left keeps
; the cursor in the EdCols cells, Top
; within the EdRows rows.

fix:
  push af        ; redraw requested
  call gapSt
  ld (EdStart),hl
  ld de,0        ; DE: the column

.col:
  ld bc,(Gap)
  or a
  sbc hl,bc
  add hl,bc
  jr z,.at       ; at the cursor
  ld a,(hl)
  call adv
  inc hl
  jr .col

.at:
  ld (Col),de
  ld a,(Vert)
  or a
  jr nz,.keep    ; a move up or down
  ld (Want),de

.keep:
  xor a
  ld (Vert),a
  pop af
  ld c,a         ; keep through .back
  ex de,hl
  ld de,(EdLeft)
  rst subDE      ; HL: its cell
  jr c,.left     ; before the cells
  ld a,h
  or a
  jr nz,.left
  ld a,l
  ld hl,EdCols
  cp (hl)
  jr c,.rows     ; within them

; Out of view: Left EdStep to 7 more
; columns before the cursor, from 0.

.left:
  ld c,0         ; columns changed
  ld hl,(Col)
  ld de,(EdStep)
  add hl,de
  jr c,.on       ; that many or more
  ld hl,0

.on:
  ld a,l
  and $F8        ; a multiple of 8
  ld l,a
  ld (EdLeft),hl

; Back from the cursor's line to find
; Top. Further than row Deep, the last
; but after a page, puts the cursor
; there.

.rows:
  ld hl,(EdStart)
  ld b,0         ; B: rows above

.back:
  ld de,(Top)
  rst subDE
  add hl,de
  jr c,.top      ; above Top
  jr z,.found    ; HL is Top
  ld a,(Deep)
  cp b
  jr z,.top
  inc b
  push bc
  dec hl         ; its LF
  call lineSt    ; the line before
  pop bc
  jr .back

.top:
  ld c,0         ; rows changed
  ld (Top),hl

.found:
  ld a,b
  ld (Row),a     ; the cursor's row
  ld a,(EdRows)
  dec a
  ld (Deep),a
  ret

; Draw the rows from Top, each built in
; Scr and sent before the next, with a
; message in row MsgRow. That is the
; text's last of four rows, or a row of
; its own. Then put the cursor.

paint:
  ld a,c         ; zero: all rows
  or a
  jr z,show
  jp p,edNote    ; an arrow
  ld hl,(EdStart)
  ld a,(Row)
  ld b,a
  jr drawText

edNote:
  ld a,(MsgRow)
  ld b,a
  ld c,0
  jr drawText

; Find enters here after a dialogue.

show:
  call leaveBox
  ld hl,(Top)
  ld bc,0

drawText:
  call clrScr
  push bc
  ld a,(MsgRow)
  cp b
  jr nz,.text
  ld a,(Msg+1)   ; texts above page 0
  or a
  jr z,.none
  ld hl,(Msg)    ; DE: Scr
  call text
  jr .send

.none:
  rst isTerm
  jr z,.text     ; LCD shares the row
  call editName
  ld de,Scr
  call nameAt    ; up to 12 cells
  ld de,Scr+13
  ld hl,HelpV+13 ; F1 Help
  ld a,(EdCols)
  cp 33
  jr c,.keys
  ld hl,HelpV    ; Esc Back too

.keys:
  call text
  jr .send

.text:
  ld a,h
  or a
  jr z,.send     ; past the text
  push hl
  call line      ; HL: the next line
  ex (sp),hl     ; this one
  push af
  call selMark
  pop af
  pop hl
  jr nc,.send
  ld h,0         ; the text ended

.send:
  pop bc
  push bc
  push hl
  call edSend
  pop hl
  pop bc
  ld a,c
  or a
  jr nz,edNote
  inc b
  ld a,(MsgRow)
  cp b
  jr nc,drawText
  ld a,(Col)
  ld hl,EdLeft
  sub (hl)
  ld e,a         ; the cell
  ld a,(Row)
  jp curAt

; The line from HL to Scr, from column
; EdLeft for EdCols cells. HL: the next
; line. CY: the text ended. Scr holds
; spaces, so a tab only moves on. One
; can pass the row's end by 7 cells.

line:
  ld de,(EdLeft)
  call toCol     ; its first character
  ld de,Scr      ; DE: the cell

.run:
  call toStop    ; BC: bytes in a run
  scf
  ret z          ; the end
  ld a,(EdCols)
  add a,LOW(Scr)
  sub e
  dec a          ; cells left, less one
  cp 80
  jr nc,.rest    ; none
  inc a
  inc b
  dec b
  jr nz,.cells
  cp c
  jr nc,.byte    ; the run fits

.cells:
  ld b,0
  ld c,a

.byte:
  ld a,(hl)
  cp SPACE
  jr c,.ctl
  ldi
  jp pe,.byte    ; BC is not 0
  jr .run

.ctl:
  inc hl
  cp LF
  ret z          ; NC
  cp CR
  jr z,.run      ; its LF follows
  push hl
  ld hl,(EdLeft)
  add hl,de
  ld bc,Scr
  or a
  sbc hl,bc      ; the tab's column
  ld a,h
  pop hl
  cp TabPage
  jr c,.tab
  inc de         ; one space
  jr .run

.tab:
  inc de
  ld a,e
  sub LOW(Scr)
  and 7          ; Left is a multiple
  jr nz,.tab     ; of 8: so is the stop
  jr .run

; Past the rest of the line.

.rest:
  ld a,LF
  cpir
  ret z          ; NC
  call toStop
  jr nz,.rest
  scf
  ret

; At Gap, HL moves past the gap. BC:
; the bytes from HL to the gap or the
; text's end. Z: HL at the end. Keeps
; DE.

toStop:
  push de
  ld de,(Gap)
  rst subDE
  add hl,de      ; Z kept
  jr c,.to       ; before the gap
  jr nz,.past
  ld hl,(Tail)

.past:
  ld de,(Lim)

.to:
  push hl
  ex de,hl
  rst subDE
  ld b,h
  ld c,l
  pop hl
  pop de
  ret

; Messages of up to twenty cells, each
; ending as a Help row does.

HelpV:    DB    "Esc Back     F1 Hel"
  DB 'p'+80h
ViewMsg:  DB    "View onl",'y'+80h
FullMsg:  DB    "Text ful",'l'+80h
NotMsg:   DB    "Not saved: text kep"
  DB 't'+80h

EdKeys:   DB    KUP
  DW up
  DB KDOWN
  DW down
  DB KLEFT
  DW goLeft
  DB KRIGHT
  DW goRight
  DB KPGUP
  DW pgUp
  DB KPGDN
  DW pgDown
  DB KHOME
  DW toHome
  DB KEND
  DW toEnd
  DB CR
  DW split
  DB TAB
  DW insert
  DB 8
  DW rubout
  DB DELCH
  DW rubout
  DB 3           ; Ctrl-C, X and V
  DW clipOut
  DB 24
  DW clipCut
  DB 22
  DW clipIn
  DB 6           ; Ctrl-F
  DW findKey
  DB 18          ; Ctrl-R
  DW replKey
  DB 19          ; Ctrl-S
  DW save
  DB ESC
  DW quit
  DB 0           ; every other key
  DW edChar
