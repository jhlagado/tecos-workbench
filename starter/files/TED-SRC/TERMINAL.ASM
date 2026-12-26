; Shadow screen. While it is on, the
; presenter does not send its output:
; it moves its cursor with trmAt, writes
; cells with trmChr and erases with
; trmEl and trmCls, all into the wanted
; screen, marking the rows it writes.
; On ABI 6.11 displays trmFlu writes
; marked rows directly with TN_ROW.
; Elsewhere trmFlu compares each
; marked row with the shown screen,
; sends only the span that differs, uses
; ESC [ K for a blank tail, and then
; places the cursor. A keystroke that
; changes one cell sends a few bytes
; instead of a repainted
; row and status row.
;
; Cells hold ASCII with bit 7 set for
; reverse video. Each screen row is
; found through a row map (TrmWmap,
; TrmSmap), so moving rows rotates the
; maps. The bell is sent at once.

; EditorTerminalCodeStart

trmCodst:

; Clear the terminal directly, then
; route output through the shadow screen
; with both screens blank. Used for
; every full repaint.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorTerminalOn

trmOn:

  call trmOff
  ld de,CleHom
  call outTex

; Tecos: the text rows are the scroll
; region, so moving them never disturbs
; the status row

  ld a,(TrmIch)
  or a
  call nz,trmReg
  ld hl,ScrWan
  ld de,ScrWan+1
  ld bc,MAXCOL*MAXROW-1
  ld (hl),' '
  ldir

; Only byte output keeps a copy of the
; screen at the top of the arena.

  ld a,(TrmIch)
  cp 11
  jr nc,.maps
  ld hl,ScrWan
  ld de,(TexLim)
  ld bc,MAXCOL*MAXROW
  ldir

.maps:
  ld hl,TrmWmap
  ld b,2

.map:
  xor a

; EditorTerminalOnMap

.onmp:

  ld (hl),a
  inc hl
  inc a
  cp MAXROW
  jr nz,.onmp
  djnz .map
  ld hl,ScrDir
  ld b,MAXROW
  call trmZero
  ld (TrmPv),a
  ld hl,TrmRow
  ld b,TRMSTAN
  call trmZero
  ld (TrmHint),a
  inc a
  ld (TrmSha),a
  ret

; Send ESC [ 1 ; T r: the text rows are
; the scroll region. The terminal homes
; its cursor, where the clear left it.
;@ROUTINE out A clobbers carry,zero,sign,parity,halfCarry,BC
; EditorTerminalRegion

trmReg:

  call trmCsi
  ld a,'1'
  rst $08
  ld a,';'
  rst $08
  ld a,(TexRows)
  call trmDec
  ld a,'r'
  rst $08
  ret

; Zero B bytes from HL. Returns A = 0.
;@ROUTINE in B,HL out A,B,HL clobbers carry,zero,sign,parity,halfCarry
; EditorTerminalZero

trmZero:

  xor a

; EditorTerminalZeroLoop

.zerlo:

  ld (hl),a
  inc hl
  djnz .zerlo
  ret

;@ROUTINE out A clobbers carry,zero,sign,parity,halfCarry
; EditorTerminalOff

trmOff:

  xor a
  ld (TrmSha),a
  ret

; Write the byte in A at the
; presentation's cursor: a character
; goes into its cell, clipped at
; Columns, with TrmAtt's reverse video;
; CR and LF move the cursor; the bell is
; sent at once. Other controls are left
; out.
;@ROUTINE in A out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalPut

trmChr:

  ld e,a
  cp ' '
  jr nc,.chr
  cp 13
  jr z,.cr
  cp 10
  jr z,.lf
  cp 7
  ret nz
  ld c,6
  jp callBdos

; EditorTerminalCarriageReturn

.cr:

  xor a
  ld (TrmCol),a
  ld (TrmPv),a
  ret

; EditorTerminalLineFeed

.lf:

  ld hl,TrmRow
  inc (hl)
  xor a
  ld (TrmPv),a
  ret

; Characters follow each other along a
; row, so the cell address is worked out
; once after each cursor move
; and then advanced.

.chr:

  ld a,(TrmCol)
  ld hl,Columns
  cp (hl)
  ret nc
  ld c,a
  inc a
  ld (TrmCol),a
  ld a,(TrmAtt)
  or e
  ld e,a
  ld hl,(TrmPtr)
  ld a,(TrmPv)
  or a
  jr nz,.chrp
  ld a,(TrmRow)
  call trmWad
  ld a,1
  ld (TrmPv),a

; EditorTerminalCharacterPointer

.chrp:

  ld a,(hl)
  inc hl
  ld (TrmPtr),hl
  cp e
  ret z
  dec hl
  ld (hl),e
  ld a,(TrmRow)

; Mark row A as written
; since the last flush.
; EditorTerminalMark

trmMark:

  ld e,a
  ld d,0
  ld hl,ScrDir
  add hl,de
  ld (hl),1
  ret

; Move the presentation's cursor to row
; A, column 0.
;@ROUTINE in A out A,HL clobbers carry,zero,sign,parity,halfCarry
; EditorTerminalPositionRow

trmAt0:

  ld l,a
  ld h,0

; Move it to row L, column H.
;@ROUTINE in HL out A clobbers carry,zero,sign,parity,halfCarry
; EditorTerminalPosition

trmAt:

  ld (TrmRow),hl
  xor a
  ld (TrmPv),a
  ret

; Plain video, the cursor home, and the
; wanted screen blank with every row
; marked, as CleHom leaves it.
;@ROUTINE out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalClearScreen

trmCls:

  xor a
  ld (TrmAtt),a
  ld l,a
  ld h,a
  call trmAt
  ld hl,ScrWan
  ld de,ScrWan+1
  ld bc,MAXCOL*MAXROW-1
  ld (hl),' '
  ldir
  ld hl,ScrDir
  ld b,MAXROW

; EditorTerminalClearMark

.clsma:

  ld (hl),1
  inc hl
  djnz .clsma
  ret

; Erase from the cursor to the row's
; end, as ESC [ K does.
;@ROUTINE out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalEraseLine

trmEl:

  ld a,(TrmCol)
  ld c,a
  ld a,(Columns)
  sub c
  ret z
  ret c
  ld b,a
  ld a,(TrmRow)
  call trmWad

; EditorTerminalEraseLoop

.ello:

  ld (hl),' '
  inc hl
  djnz .ello
  ld a,(TrmRow)
  jr trmMark

; HL = wanted cell and DE = shown cell
; at row A, column C. Preserves BC.
;@ROUTINE in A,C out HL,DE clobbers A,carry,zero,sign,parity,halfCarry
; EditorTerminalBothAddresses

trmRws:

  push af
  ld hl,TrmSmap
  call trmMapa
  ld de,(TexLim)
  add hl,de
  ex de,hl
  pop af

; HL = wanted cell at row A, column C.
; Preserves BC, DE.
;@ROUTINE in A,C out HL clobbers A,carry,zero,sign,parity,halfCarry
; EditorTerminalWantAddress

trmWad:

  push de
  ld hl,TrmWmap
  call trmMapa
  ld de,ScrWan
  add hl,de
  pop de
  ret

; HL = slot * MAXCOL + C, the
; slot read from the row map at HL for
; row A. Preserves BC.
;@ROUTINE in A,C,HL out HL clobbers A,carry,zero,sign,parity,halfCarry,DE
; EditorTerminalMapAddress

trmMapa:

  ld e,a
  ld d,0
  add hl,de
  ld l,(hl)
  ld h,d
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,hl
  ld d,h
  ld e,l
  add hl,hl
  add hl,hl
  add hl,de
  ld e,c
  ld d,0
  add hl,de
  ret

; Rotate the first T entries of the row
; map at HL (T text rows): A = 4 moves
; the rows up, so row 0's slot becomes
; the last text row's; otherwise down.
;@ROUTINE in A,HL clobbers A,carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalRotate

trmRot:

  ld d,a
  ld a,(TexRows)
  dec a
  ld c,a
  ld a,d

; Rotate the C+1 entries from HL the
; same way. C is at least 1.
;@ROUTINE in A,C,HL clobbers A,carry,zero,sign,parity,halfCarry,BC,DE,HL

trmRotn:

  ld b,0
  cp 4
  jr nz,.rodn
  ld a,(hl)
  ld d,h
  ld e,l
  inc hl
  ldir
  ld (de),a
  ret

; EditorTerminalRotateDown

.rodn:

  add hl,bc
  ld a,(hl)
  ld d,h
  ld e,l
  dec hl
  lddr
  ld (de),a
  ret

; Move the wanted text rows one row up
; (A = 4) or down (A = 5) after the view
; moved a line. The vacated row is drawn
; next. On the Tecos console, TrmHint
; records the same move for the terminal
; flush and only the new row is marked.
; Elsewhere every text row is marked
; and redrawn.
;@ROUTINE in A clobbers A,carry,zero,sign,parity,halfCarry,C,DE,HL
; EditorTerminalMove

trmMove:

  push bc
  ld hl,TrmWmap
  call trmRot
  xor a
  ld (TrmPv),a
  pop bc         ; B = the new row
  ld a,(TrmIch)
  or a
  jr z,.mvall
  ld a,b
  or a
  ld a,5         ; new row 0: the text
                 ; moved down
  jr z,.mvhi
  ld a,4

; EditorTerminalMoveHintSet

.mvhi:

  ld (TrmHint),a
  ld a,b
  jp trmMark

; EditorTerminalMoveAll

.mvall:

  ld hl,ScrDir
  ld a,(TexRows)
  ld c,a

; EditorTerminalMoveMarkLoop

.mvml:

  ld (hl),1
  inc hl
  dec c
  jr nz,.mvml
  ret

; Send the differences of every marked
; row, then place the cursor where the
; presentation left it.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorTerminalFlush

trmFlu:

  ld a,(TrmSha)
  or a
  ret z
  call trmScrl
  call trmLmv
  xor a
  ld (TrmFr),a

; EditorTerminalFlushRow

.flro:

  ld a,(TrmFr)
  ld e,a
  ld d,0
  ld hl,ScrDir
  add hl,de
  ld a,(hl)
  or a
  jr z,.flnx
  ld (hl),0
  ld a,(TrmIch)
  cp 11
  jr c,.bytes
  ld a,(TrmFr)
  ld d,a
  ld e,0
  ld c,e
  call trmWad
  ld a,(Columns)
  ld b,a
  ld c,TN_ROW
  call TEC_SVC
  ld a,$FF       ; Cursor moved past
  ld (PhyRow),a  ; the last cell.
  jr .flnx

.bytes:
  call trmRowf

; EditorTerminalFlushNext

.flnx:

  ld hl,TrmFr
  inc (hl)
  ld a,(TexRows)
  cp (hl)
  jr nc,.flro
  ld a,(TrmRow)
  ld b,a
  ld a,(TrmCol)
  ld c,a
  jp trmGo
