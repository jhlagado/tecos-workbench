; F9, included by cmdr.asm: a menu of
; commands from CMDR.MNU, a text file of
; lines Label=command. The active
; panel's volume can have its own. The
; other set is the one on CMDR's own
; drive, and Tab changes between them.
; When they are one drive there is one
; set. The last two rows show the whole
; command, its $ the current file. A
; line with no command does nothing.
; Enter runs the command, Ctrl-Enter
; puts it on the command line to edit
; and Escape goes back. F9 again shows
; the space, and so does F9 with no
; menu at all. The text is at TxBuf.

menuKey:
  ld a,(ix+PDRV)

.set:
  call menuLd
  jr nc,.open
  call .other
  call menuLd
  jp c,infoKey

.open:
  ld a,(Height)
  sub 2
  ld (Page),a    ; act puts it back
  call listBox
  call homeKey

.loop:
  ld ix,VList
  call drawPick
  call menuCmd
  call clrScr    ; keeps AF
  jr nc,.text
  or a
  call nz,note   ; why it cannot run
  jr .hint

.text:
  ld c,a
  ld b,0
  ld hl,RUNTXT
  ldir
  cp 21
  jr nc,.show    ; it needs both rows

; The set's drive and the keys.

.hint:
  ld de,Scr+20
  ld a,(Tgt)
  call drvAt
  ld hl,HintTx
  call text

.show:
  ld ix,VList
  ld a,(Page)
  ld c,2
  call scrTo
  call getKey
  cp ESC
  jp z,act
  cp CR
  jr z,.take
  cp TAB
  jr z,.tab
  cp KINFO
  jr z,.info
  ld hl,MoveTab
  call keyIn
  jr .loop

.tab:
  call act
  call .other
  jr .set

.info:
  call act
  call clear     ; the list off
  jp infoKey

.take:
  xor a
  call modOn
  push af
  call menuCmd
  pop bc
  jr c,.loop     ; nothing to run
  call act
  bit 1,b        ; Ctrl
  jp nz,runFld
  ld a,$1F       ; keep the drive
  jp runGo

; A: the drive of the set not on show.

.other:
  ld a,(ExeDrv)
  ld hl,Tgt
  cp (hl)
  ret nz
  ld a,(ix+PDRV)
  ret

; Drive A's menu, now (Tgt), and its
; lines counted. CY: no file, over 255
; lines or no line with a command.

menuLd:
  ld (Tgt),a
  ld hl,MnuName
  call loadTx
  ret c
  ld de,0
  ld c,d         ; no command yet

.line:
  ld a,(hl)
  cp $1A
  jr z,.end
  inc e          ; the last may lack LF
  scf
  ret z          ; a count is a byte
  push hl
  call cmdAt
  pop hl
  jr c,.skip
  ld c,a

.skip:
  ld a,(hl)
  cp $1A
  jr z,.end
  inc hl
  cp LF
  jr nz,.skip
  jr .line

.end:
  ld (VList+PCNT),de
  ld a,c
  cp 1           ; CY: no command
  ret

; HL: line A.

menuAt:
  ld hl,TxBuf
  ld b,a
  inc b
  jr .from

.past:
  ld a,(hl)
  inc hl
  cp LF
  jr nz,.past

.from:
  djnz .past
  ret

; Line C's label to DE, 19 cells at
; most, for pickRow.

menuRow:
  ld a,c
  call menuAt
  ld b,19

.cell:
  ld a,(hl)
  inc hl
  cp SPACE
  ret c          ; no command
  cp '='
  ret z
  ld (de),a
  inc de
  djnz .cell
  ret

; The current line's command as expand
; leaves it, with IX the active panel.

menuCmd:
  ld a,(Active)
  call panA
  ld a,(VList+PCUR)
  call menuAt
  call cmdAt
  jp nc,expand
  xor a          ; no note
  scf
  ret

; HL: a line. NC: HL at its command and
; A the first byte. CY: it has none.

cmdAt:
  ld a,(hl)
  cp SPACE
  ret c
  inc hl
  cp '='
  jr nz,cmdAt
  dec hl
  call lead
  cp SPACE
  ret

HintTx:   DB    "Tab Set  F9 Inf"
  DB 'o'+80h
