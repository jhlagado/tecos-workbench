; CMDR's command line row and launch
; texts, included by cmdr.asm after
; run.asm.

; A is zero at rest, otherwise the
; length including the cursor. Leave
; the last cell for the busy mark.

runScr:
  push af
  call clrScr
  call runDrv
  ld a,'>'
  ld (de),a
  inc de
  pop af
  or a
  jr z,.send
  dec a
  ld c,a         ; text length
  ld a,(RUNTAIL)
  cp $FE         ; CY: text follows
  sbc a,a
  and $F8        ; show 8 cells of it
  ld hl,(Size)
  add a,l
  sub 5          ; cells before it
  cp c
  jr c,.tail
  ld a,c

.tail:
  ld b,a         ; visible byte count
  ld a,c
  sub b
  add a,LOW(RUNTXT)
  ld l,a
  ld h,0
  ld a,b
  call fldTx     ; DE at the _
  inc de
  call runRest   ; Scr holds it all

.send:
  ld bc,(Size)
  dec b
  ld a,c
  cp 32
  jr c,.row
  dec b          ; above the key bar

.row:
  jp edSend

ComTx:    DB    "COM"
SvcTx:    DB    "SVC"
Mn3Tx:    DB    "MN3"
CmdTx:    DB    "CMD"
ExtName:  DB    "CMDR    EXT"
MnuName:  DB    "CMDR    MNU"
HlpName:  DB    "CMDRHELPHLP"
BackTx    EQU   ExtName
HexTx:    DB    "HEX",SPACE+80h
TedTx:    DB    "TED",SPACE+80h
BasicTx:  DB    "BASIC",SPACE+80h
