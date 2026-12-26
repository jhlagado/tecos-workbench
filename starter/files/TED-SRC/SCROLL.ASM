; TED terminal routines from trmScrl.

; On Tecos's console, when trmMove left
; TrmHint for a view moved up or down a
; line, move the terminal's rows instead
; of redrawing them: one line delete or
; insert at the top of the scroll
; region, which is the text rows, so the
; status row stays put. The shown screen
; moves the same way and the rows are
; then compared as usual, which leaves
; only the new line to draw.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorTerminalScroll

trmScrl:

  ld a,(TexRows)
  dec a
  ret z
  ld hl,TrmHint
  ld a,(hl)
  ld (hl),0
  or a
  ret z          ; the view kept its
                 ; place

; EditorTerminalScrollGo

.scgo:

  ld (TrmKb),a   ; 4: text moved up, 5:
                 ; down
  cp 4
  ld a,'M'
  jr z,.scg1
  ld a,'L'

; EditorTerminalScrollGoLine

.scg1:

; one line delete or insert at the top
; of the scroll region, which ends above
; the status row

  ld b,0
  call trmLine
  ld a,(TrmIch)
  cp 11
  ret nc         ; No shown map.
  ld a,(TrmKb)
  ld hl,TrmSmap
  call trmRot
  ld a,(TrmKb)   ; the shown row that
                 ; came free is blank
  cp 4
  ld a,0
  jr nz,trmScbr
  ld a,(TexRows)
  dec a

; EditorTerminalScrollBlankRow

trmScbr:

  ld c,0
  call trmRws
  ld b,MAXCOL
  ld a,' '

; EditorTerminalScrollBlankLoop

.scblo:

  ld (de),a
  inc de
  djnz .scblo
  ret

; On Tecos's console, when rmPres moved
; the wanted rows below row K a line,
; down for a line that came at K, as
; Enter makes, or up for one that went,
; as joining two lines does, move the
; terminal's rows below it the same way
; with one line insert or delete, as
; trmScrl does for the whole screen.
; rmPres leaves K in RmJ and 5 or 4 in
; TrmLmh.
;@ROUTINE out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalLineMove

trmLmv:

  ld hl,TrmLmh
  ld a,(hl)
  ld (hl),0
  or a
  ret z          ; no line moved
  ld c,a
  ld a,(TrmIch)
  cp 11
  ret nc         ; rmPres marked every
                 ; moved row for us.
  or a
  ret z
  ld a,(TexRows)
  cp 3
  ret c
  dec a
  ld hl,RmJ
  sub (hl)
  ret z          ; no row below K
  ret c
  ld b,(hl)
  ld a,b
  ld (TrmFr),a
  ld a,c
  cp 4
  ld a,'M'
  jr z,.lmgo
  ld a,'L'

; EditorTerminalLineMoveGo

.lmgo:

  ld (TrmKb),a
  call trmLine
  ld a,(TrmFr)
  ld e,a
  ld d,0
  ld hl,TrmSmap
  add hl,de      ; the shown map at K
  ld a,(TexRows)
  dec a
  sub e
  ld c,a
  ld a,(TrmKb)
  sub 'M'-4      ; M: 4, up
  call trmRotn

; Deleted, K's slot went last; inserted,
; the last row's came to K: either is
; then blank.

  ld a,(TrmKb)
  cp 'M'
  ld a,(TrmFr)
  jr nz,.lmbl
  ld a,(TexRows)
  dec a

; EditorTerminalLineMoveBlank

.lmbl:

  jr trmScbr

; Send ESC [ A at row B, column 1:
; insert (L) or delete (M) a line there.
; Tecos leaves the cursor in column 1.
;@ROUTINE in A,B out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalLine

trmLine:

  ld (TrmKk),a
  ld c,0
  call trmGo
  call trmCsi
  ld a,(TrmKk)
  rst $08
  ret

; One marked row: F is the first
; differing cell, L1 one past the last,
; and K one past the last wanted cell
; that is not a plain space (20h).
; Reverse-video space (A0h) is kept.
; Cells F to min(L1, K) - 1 are sent.
; Differences from K on are
; cleared with ESC [ K.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorTerminalRowFlush

trmRowf:

  ld a,(TrmFr)
  ld c,0
  call trmRws
  ld (TrmWp),hl
  ld (TrmSp),de
  ld a,(Columns)
  ld b,a
  ld c,0

; EditorTerminalFirstLoop

.firlo:

  ld a,(de)
  cp (hl)
  jr nz,.first
  inc hl
  inc de
  inc c
  djnz .firlo
  ret

; EditorTerminalFirst

.first:

  ld a,c
  ld (TrmFc),a
  ld a,(Columns)
  ld b,a
  ld e,a
  ld d,0
  ld hl,(TrmSp)
  add hl,de
  push hl
  ld hl,(TrmWp)
  add hl,de
  pop de

; EditorTerminalLastLoop

.laslo:

  dec hl
  dec de
  ld a,(de)
  cp (hl)
  jr nz,.last
  djnz .laslo

; EditorTerminalLast

.last:

  ld a,b
  ld (TrmLl),a
  call trmShift
  jr z,trmRowf
  ld a,(Columns)
  ld b,a
  ld e,a
  ld d,0
  ld hl,(TrmWp)
  add hl,de

; EditorTerminalKeepLoop

.keelo:

  dec hl
  ld a,(hl)
  cp ' '
  jr nz,.keep
  djnz .keelo

; EditorTerminalKeep

.keep:

  ld a,(TrmLl)
  cp b
  jr c,.span
  ld a,b

; EditorTerminalSpan

.span:

  ld (TrmKk),a
  ld a,b
  ld (TrmKb),a
  ld a,(TrmKk)
  ld hl,TrmFc
  sub (hl)
  jr z,.tail
  jr c,.tail
  ld a,(TrmFr)
  ld b,a
  ld c,(hl)
  call trmGo
  ld a,(TrmFr)
  ld hl,TrmFc
  ld c,(hl)
  call trmRws
  ld a,(TrmFc)
  ld b,a
  ld a,(TrmKk)
  ld (PhyCol),a
  sub b
  ld b,a

; EditorTerminalWriteLoop

.wrlo:

  ld a,(hl)
  push af
  and $80
  call trmAtr
  pop af
  ld (de),a
  and $7F
  rst $08
  inc hl
  inc de
  djnz .wrlo

; Differences past the last kept cell
; are blank in the wanted row and are
; cleared with ESC [ K.
; EditorTerminalTail

.tail:

  ld a,(TrmKb)
  ld hl,TrmLl
  cp (hl)
  ret nc
  ld hl,TrmFc
  cp (hl)
  jr nc,.tailp
  ld a,(hl)

; EditorTerminalTailPosition

.tailp:

  ld c,a
  ld a,(TrmFr)
  ld b,a
  call trmGo
  xor a
  call trmAtr
  call trmCsi
  ld a,'K'
  rst $08
  ld a,(PhyCol)
  ld c,a
  ld a,(Columns)
  sub c
  ld b,a
  ld a,(TrmFr)
  call trmRws

; EditorTerminalTailLoop

.talo:

  ld a,' '
  ld (de),a
  inc de
  djnz .talo
  ret

; On Tecos's console, a differing span
; of five or more cells that is the
; shown row moved one cell right or left
; from F is an inserted or deleted
; character: send ESC [ @ or ESC [ P at
; F, move the shown row the same way,
; and return Z so the row is compared
; again. NZ otherwise.
;@ROUTINE out A,zero clobbers carry,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalShift

trmShift:

  ld a,(TrmIch)
  or a
  jr z,.shno
  ld a,(TrmLl)
  ld hl,TrmFc
  sub (hl)
  cp 5
  jr c,.shno
  dec a
  ld (TrmKk),a
  ld a,(TrmFr)
  ld c,(hl)
  call trmRws
  push hl
  push de
  inc hl
  call trmSame
  pop de
  pop hl
  ld a,'@'
  jr z,.shgo
  inc de
  call trmSame
  ld a,'P'
  jr z,.shgo

; EditorTerminalShiftNo

.shno:

  or 1
  ret

; EditorTerminalShiftGo

.shgo:

; the final byte, until the row is
; compared again

  ld (TrmKb),a
  ld a,(TrmFr)
  ld b,a
  ld a,(TrmFc)
  ld c,a
  call trmGo
  call trmCsi
  ld a,(TrmKb)
  rst $08
  ld a,(TrmFc)
  ld c,a
  ld a,(Columns)
  dec a
  sub c
  ld b,0
  ld c,a         ; cells that move: F+1
                 ; to the last column
  push bc
  ld a,(Columns)
  dec a
  ld c,a
  ld a,(TrmFr)
  call trmRws    ; DE = last shown cell
                 ; of the row
  pop bc
  ld a,(TrmKb)
  cp '@'
  jr nz,.shdel
  ld h,d
  ld l,e
  dec hl
  lddr           ; a shift spans at
                 ; least five cells
  inc hl
  ld (hl),' '
  xor a
  ret

; EditorTerminalShiftDelete

.shdel:

  push de
  ld a,(TrmFr)
  ld hl,TrmFc
  ld c,(hl)
  call trmRws
  pop hl         ; HL = last shown cell
  push hl
  ld a,(TrmFc)
  ld c,a
  ld a,(Columns)
  dec a
  sub c
  ld c,a
  ld b,0
  ld h,d
  ld l,e
  inc hl
  ldir
  pop hl
  ld (hl),' '
  xor a
  ret

; Z when the TrmKk cells at HL equal
; those at DE; trmSamb compares B cells.
;@ROUTINE in DE,HL out A,zero clobbers carry,sign,parity,halfCarry,B,DE,HL
; EditorTerminalSame

trmSame:

  ld a,(TrmKk)
  ld b,a

; EditorTerminalSameCount

trmSamb:

; EditorTerminalSameLoop

.samlo:

  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz .samlo
  ret

; Move the terminal cursor to row B,
; column C unless it is already there.
; The position is kept in PhyRow and
; PhyCol before it is sent, so nothing
; here needs the stack
; beyond the output call.
;@ROUTINE in B,C out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorTerminalGo

trmGo:

  ld a,(PhyRow)
  cp b
  jr nz,.gose
  ld a,(PhyCol)
  cp c
  ret z

; EditorTerminalGoSend

.gose:

  ld a,b
  ld (PhyRow),a
  ld a,c
  ld (PhyCol),a
  ld a,(TrmIch)
  cp 12
  jr c,.cup
  ld d,b
  ld e,c
  ld bc,TN_ROW
  jp TEC_SVC

.cup:
  call trmCsi
  ld a,(PhyRow)
  inc a
  call trmDec
  ld a,';'
  rst $08
  ld a,(PhyCol)
  inc a
  call trmDec
  ld a,'H'
  rst $08
  ret

; Select reverse video when A is 80h,
; normal when 0,
; unless already selected.
;@ROUTINE in A out A clobbers carry,zero,sign,parity,halfCarry
; EditorTerminalAttribute

trmAtr:

  push hl
  ld hl,PhyAtt
  cp (hl)
  pop hl
  ret z
  ld (PhyAtt),a
  or a
  ld a,'0'
  jr z,.atrs
  ld a,'7'

; EditorTerminalAttributeSend

.atrs:

  push af
  call trmCsi
  pop af
  rst $08
  ld a,'m'
  rst $08
  ret

; Send A (1-99) in decimal.
;@ROUTINE in A out A clobbers carry,zero,sign,parity,halfCarry,BC
; EditorTerminalDecimal

trmDec:

  ld b,'0'-1

; EditorTerminalDecimalTens

.decte:

  inc b
  sub 10
  jr nc,.decte
  add a,10+'0'
  ld c,a
  ld a,b
  cp '0'
  jr z,.declo    ; A leading zero is
                 ; left out.
  rst $08

.declo:
  ld a,c
  rst $08        ; Then the last digit.
  ret

; Send A to the console now. Preserves
; BC, DE, HL in TrmSav.
;@ROUTINE in A out A clobbers carry,zero,sign,parity,halfCarry
; EditorTerminalRaw

; RST 1's slot holds its first
; instruction, LD (TrmSav),HL, then
; jumps here.

trmRaw:
  ld (TrmSav+2),de
  ld (TrmSav+4),bc
  ld e,a
  ld c,6
  call callBdos
  ld hl,(TrmSav)
  ld de,(TrmSav+2)
  ld bc,(TrmSav+4)
  ret

; Start a display control sequence.

trmCsi:
  ld a,27
  rst $08
  ld a,'['
  rst $08
  ret

; EditorTerminalCodeEnd

trmCoden:
