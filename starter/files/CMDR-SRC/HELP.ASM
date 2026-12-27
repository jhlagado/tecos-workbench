; Help for the browser and editor.
; HL points to rows of up to 20 bytes,
; bit 7 set on each one's last, with
; ENDROW after them. They take the full
; height of the display, centred.
; Redraw the previous view on exit.
; Up and Down scroll a row when there
; are more. Esc and F1 go back.

LCDUP     EQU   0
LCDDOWN   EQU   1
LCDLEFT   EQU   $7F
ENDROW    EQU   $80

help:
  push hl
  call listBox
  ld hl,HelpArw
  call .glyphs
  pop hl
  ld c,0         ; rows above the view

.draw:
  push hl
  push bc
  ld a,c
  call skipTx
  ld b,0

.row:
  push bc
  call clrScr
  ld a,(hl)
  cp ENDROW
  call nz,helpTx ; else a blank row
  pop af         ; the row
  push af
  push hl
  call rowOut
  pop hl
  pop bc
  inc b
  ld a,(Height)
  cp b
  jr nz,.row
  push hl        ; the row below
  call getKey
  pop de
  pop bc
  pop hl
  cp ESC
  jr z,.done
  cp KHELP
  jr z,.done
  cp KDOWN
  jr z,.down
  cp KUP
  jr nz,.draw
  inc c
  dec c
  jr z,.draw     ; the first in view
  dec c
  jr .draw

.down:
  ld a,(de)
  cp ENDROW
  jr z,.draw     ; the last in view
  inc c
  jr .draw

.done:
  call act       ; restore panel IX
  ld hl,CgBuf    ; restore slots 0, 1

.glyphs:
  ld d,$40       ; first CGRAM byte
  ld bc,16*256+LCDDAT
  jp cgSlots

; The row at HL to DE, HL past it. A
; terminal has no arrows and gets words.

helpTx:
  rst isTerm
  jr z,text

.ch:
  ld a,(hl)
  and 7Fh
  cp LCDARR
  jr nc,.arrow
  cp LCDDOWN+1
  jr c,.arrow
  ld (de),a
  inc de

.next:
  bit 7,(hl)
  inc hl
  jr z,.ch
  ret

.arrow:
  push hl
  and 3          ; 7Eh right, 7Fh left
  ld hl,ArrowTx
  call textA
  pop hl
  jr .next

ArrowTx:  DB    "U",'p'+80h
  DB "D",'n'+80h
  DB "Righ",'t'+80h
  DB "Lef",'t'+80h

; HL past A texts that end at a byte
; with bit 7 set. B ends 0.

skipTx:
  ld b,a
  inc b
  jr .from

.past:
  bit 7,(hl)
  inc hl
  jr z,.past

.from:
  djnz .past
  ret

; The text at HL to Scr's start, the
; rest of it cleared.

title:
  call clrScr
  jr text

; Text A of the table at HL to DE. HL
; and DE move past it. B ends 0, C is
; kept.

textA:
  call skipTx

; The text at HL to DE. Keeps BC.

text:
  ld a,(hl)
  and 7Fh
  ld (de),a
  inc de
  cp (hl)
  inc hl
  jr z,text      ; bit 7 clear
  ret

; Rows end at the byte with bit 7 set.

HelpTC:
  DB "F1 Help F2 Renam",'e'+80h
  DB "F3 "

; newScr's title too, eight bytes.

ViewTx:   DB    "View    F4 Edi",'t'+80h
  DB "F5 Copy F6 Mov",'e'+80h
  DB "F7 Vol F8 De",'l'+80h
  DB "F9 Info F10 Qui",'t'+80h
  DB "Ctrl+F3 Vie",'w'+80h
  DB "Ctrl+F4 Edi",'t'+80h
  DB "Ctrl+F5 Copy a",'s'+80h
  DB "Ctrl+F6 Move a",'s'+80h
  DB "Ctrl fills nam",'e'+80h
  DB "Shift starts blan",'k'+80h
  DB "Tab Swa",'p'+80h
  DB LCDLEFT,"/",LCDARR
  DB " Pane",'l'+80h
  DB "Space Mar",'k'+80h
  DB "Shift+",LCDUP,"/",LCDDOWN
  DB " Selec",'t'+80h
  DB "Enter Ope",'n'+80h
  DB "Type to ru",'n'+80h
  DB "^Enter Prefil",'l'+80h
  DB "Esc Clear/Cance",'l'+80h
  DB "^",LCDUP,"/^",LCDDOWN
  DB " Pag",'e'+80h
  DB "^",LCDLEFT,"/^",LCDARR
  DB " End",'s'+80h
  DB ENDROW

; The editor has these, then the
; viewer's.

HelpEd:
EdAsk:
  DB "Enter Save N Discar",'d'+80h
  DB "Enter Split BS De",'l'+80h
  DB "^X Cut ^V Past",'e'+80h
  DB "Type over mark",'s'+80h
  DB "^S Sav",'e'+80h
  DB "^R Replac",'e'+80h

HelpView:
  DB "Esc Bac",'k'+80h
  DB LCDUP,"/",LCDDOWN,"/"
  DB LCDLEFT,"/",LCDARR
  DB " G",'o'+80h
  DB "^",LCDUP,"/^",LCDDOWN
  DB " Pag",'e'+80h
  DB "^",LCDLEFT,"/^",LCDARR
  DB " End",'s'+80h
  DB "Shift mark line",'s'+80h
  DB "^C Copy line(s",')'+80h
  DB "^F "

; The search's title too.

FindTx:   DB    "Fin",'d'+80h
  DB ENDROW

; A00 supplies the horizontal arrows.

HelpArw:  DB    0,4,14,21,4,4,0,0
  DB 0,4,4,21,14,4,0,0
