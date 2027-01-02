; Ctrl+T toggles addresses and Ctrl+D
; switches hex and decimal: bits 0 and
; 1 of VwSource, which Code shares.

edView:
  cp K_T
  ld a,1
  jr z,.bit
  inc a

.bit:
  ld hl,VwSource
  xor (hl)
  ld (hl),a
  xor a
  ld (VwHoff),a
  ld a,b
  cp K_D         ; the base alone says
  ret nz
  bit 1,(hl)
  ld hl,HexMsg
  jr z,.say
  ld hl,DecMsg

.say:
  jp msgStr

; Choose the display. Each layout is
; listing rows, cells to a row, text
; cells without addresses, the prompt's
; row and the selection mark.

vdInit:
  ld c,0         ; TN_INFO
  call TEC_SVC
  ld a,l
  cp 32
  ld hl,OnLcd
  jr nz,.set
  bit 6,b        ; a VDP console
  jr z,.set
  ld a,1
  bit 4,b        ; claimed by a game
  jr z,.on
  ld hl,VdPage
  call vSwap
  ld a,$81

.on:
  ld (VdpOn),a
  ld a,'>'       ; no arrow glyph here
  ld (CutCell),a
  ld hl,OnVdp

.set:
  ld de,VdRows
  ld bc,19
  ldir
  ret

OnVdp:    DW    20,32
          DB    31,20,">"
          DB    $82,$81,6,$82
          DB    $90,$83,1,$84
          DB    $36,$85,$C2,$81
OnLcd:    DW    4,20
          DB    19,3,SELMARK

; LCD copies the table below as well.

VdPage:   DB    $82,$81,4,$82
          DB    $80,$83,0,$84
          DB    $37,$85,$C2,$81

; The notes for Edit's own work.

loadNote:
  call vdInit
  ld hl,LoadRow
  call showNote
  jp coRead

showNote:
  jp progress
%IF Tbug
LoadRow:  DB    "Opening editor...   "
%ELSE
LoadRow:  DB    "Loading...          "
%ENDIF
