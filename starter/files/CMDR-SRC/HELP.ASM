; Help for the panels, viewer and
; editor, from CMDRHELP.HLP on CMDR's
; own drive, which cmdrhelp.asm makes.
; It holds rows of up to 20 bytes, bit 7
; set on each one's last, with ENDROW
; after each list. A list begins at the
; row number in A. The rows take the
; full height of the display, centred.
; Redraw the previous view on exit.
; Up and Down scroll a row when there
; are more. Esc and F1 go back. The file
; loads clear of the editor's text.

HVIEW     EQU   9          ; editor's: 0
HPANEL    EQU   18
ENDROW    EQU   $80

help:
  push af
  call listBox
  ld hl,HlpName
  call sysTx
  pop bc         ; B: the row
  jr c,.none
  ld a,(hl)
  cp $1A         ; an empty file
  ld a,b
  call nz,skipTx
  jr nz,.rows

.none:
  ld hl,NoHelp

.rows:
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
  call nz,text   ; else a blank row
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

FindTx:   DB    "Fin",'d'+80h
NoHelp:   DB    "CMDRHELP.HLP missin"
  DB 'g'+80h
  DB "F3 View F4 Edi",'t'+80h
  DB "F9 Menu F10 Qui",'t'+80h
  DB "Esc Bac",'k'+80h
  DB ENDROW

; Only the save question uses this.

EdAsk:    DB    "Enter Save N Discar"
  DB 'd'+80h
