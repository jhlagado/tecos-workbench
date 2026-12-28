; Help for the browser and editor.
; HL points to rows of up to 20 bytes,
; bit 7 set on each one's last, with
; ENDROW after them. They take the full
; height of the display, centred.
; Redraw the previous view on exit.
; Up and Down scroll a row when there
; are more. Esc and F1 go back.

HCTRL     EQU   0
HSHIFT    EQU   1
HSCROLL   EQU   2
HBACK     EQU   3
HPAGE     EQU   4
HENDS     EQU   5
HCOPY     EQU   6
HMOVE     EQU   7
ENDROW    EQU   $80

help:
  push hl
  call listBox
  pop hl
  ld c,0         ; rows above the view

.draw:
  push hl
  push bc
  ld a,c
  call skipTx    ; B starts at zero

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
  jp act         ; restore panel IX

; A byte below space names a shared
; phrase. Bit 7 ends the row on either
; a phrase or the last literal byte.
; DE advances through Scr. Keep HL on
; the row while textA reads a phrase.

helpTx:
  ld a,(hl)
  and $7F
  cp SPACE
  jr nc,text     ; literal tail
  push hl
  ld hl,HWords
  call textA
  pop hl
  bit 7,(hl)
  inc hl
  jr z,helpTx
  ret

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

HelpCmdr:
  DB "F1 Help",SPACE+80h
  DB HSCROLL+80h
  DB HBACK+80h
  DB "F2 Renam",'e'+80h
  DB "F3 Vie",'w'+80h
  DB "F4 Edi",'t'+80h
  DB "(TED/BASIC",')'+80h
  DB "F5 Cop",'y'+80h
  DB "F6 Mov",'e'+80h
  DB "F7 Volume",'s'+80h
  DB "F8 Delet",'e'+80h
  DB "F9 Inf",'o'+80h
  DB "F10 Qui",'t'+80h
  DB "Ctrl: selected nam",'e'+80h
  DB HCTRL,"F3 View by nam",'e'+80h
  DB HCTRL,"F4 Edit by nam",'e'+80h
  DB HCTRL,HCOPY+80h
  DB HCTRL,HMOVE+80h
  DB "Shift: blank nam",'e'+80h
  DB HSHIFT,"F3 View fil",'e'+80h
  DB HSHIFT,"F4 Edit or ne",'w'+80h
  DB HSHIFT,HCOPY+80h
  DB HSHIFT,HMOVE+80h
  DB "Tab Swa",'p'+80h
  DB "Left/Right Pane",'l'+80h
  DB "Space Mar",'k'+80h
  DB HSHIFT,"Up/Dn Mar",'k'+80h
  DB "Enter Ope",'n'+80h
  DB "Type to ru",'n'+80h
  DB HCTRL,"Enter Prefil",'l'+80h
  DB "Esc Clear mark",'s'+80h
  DB HCTRL,HPAGE+80h
  DB HCTRL,HENDS+80h
  DB ENDROW

; The editor shares the viewer keys.

HelpEd:
  DB HSCROLL+80h
  DB HBACK+80h
  DB HCTRL,"S Sav",'e'+80h
  DB HCTRL,"X Cu",'t'+80h
  DB HCTRL,"V Past",'e'+80h
  DB HCTRL,"R Replac",'e'+80h
  DB "Enter Spli",'t'+80h
  DB "Bksp Delet",'e'+80h
  DB "Type over mark",'s'+80h

HelpView:
  DB HSCROLL+80h
  DB HBACK+80h
  DB "Arrows Mov",'e'+80h
  DB HCTRL,HPAGE+80h
  DB HCTRL,HENDS+80h
  DB HSHIFT,"arrows Selec",'t'+80h
  DB HCTRL,"C Copy line",'s'+80h
  DB HCTRL,"F "
FindTx:   DB    "Fin",'d'+80h
  DB ENDROW

; Only the save question uses this.

EdAsk:    DB    "Enter Save N Discar"
  DB 'd'+80h

; In order from HCTRL to HMOVE.

HWords:
  DB "Ctrl",'+'+80h
  DB "Shift",'+'+80h
  DB "Up/Down Scrol",'l'+80h
  DB "Esc Bac",'k'+80h
  DB "Up/Dn Pag",'e'+80h
  DB "Left/Right End",'s'+80h
  DB "F5 Copy a",'s'+80h
  DB "F6 Move a",'s'+80h
