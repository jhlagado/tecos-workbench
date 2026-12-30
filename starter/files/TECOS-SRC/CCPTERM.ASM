; Older programs call 19 to write E.
; Never pause or report cancellation.

pgPut:
  call PUTCHAR
  or a
  ret

; TN_VIEW takes [HL,DE), LF or
; CR LF lines. No sentinel or writes
; to the buffer. Enter returns a row
; number in BC and its address in HL.
; Esc returns carry. Text has no
; marker. It uses the whole width.

vPointer  EQU   '>'

svView:
  ld a,(SVCBSY)  ; loader owns LOADBUF
  or a
  scf
  ret nz
  ld a,b
  cp 2
  ccf
  ret c
  ld (Gutter),a
  ld (Base),hl
  ld (Top),hl
  ld (Current),hl
  ld (Limit),de
  or a
  sbc hl,de
  ccf
  ret c
  ld hl,(VWID)
  call VTOWN
  scf
  ret nz
  ld a,h
  cp 2
  ret c
  dec a          ; leave the last row
  ld h,a
  ld (Height),a
  ld a,(Gutter)
  or a
  ld a,h
  jr nz,.list
  ld a,1

.list:
  ld (Window),a
  ld a,l
  ld (Width),a
  xor a
  ld (Row),a
  ld hl,0
  ld (Index),hl
  ld (Shift),hl
  call vCls
  ld a,(Height)
  ld d,a
  ld e,0
  ld a,(Gutter)
  or a
  ld hl,vReadKey
  ld b,20
  jr z,.hint
  ld hl,vPickKey

.hint:
  call SVROW
  jr vPaint

vReadKey: DB    "Up/Dn scroll Esc end"
vPickKey: DB    "Enter OK    Esc back"

; Paint each visible line once. HL
; advances to the next line or Limit.

vPaint:
  ld hl,(Top)
  ld (Painted),hl
  ld c,0

.line:
  push bc
  push hl
  ld hl,Cells
  ld de,Cells+1
  ld bc,79
  ld (hl),' '
  ldir
  pop hl
  pop bc
  ld de,Cells
  ld a,(Gutter)
  or a
  jr z,.text
  ld a,(Row)
  cp c
  jr nz,.skip
  ld a,vPointer
  ld (de),a

.skip:
  inc de

.text:
  push bc
  ld bc,(Shift)
  xor a
  ld (TabCol),a

.byte:
  call vRead
  jr c,.send
  push af
  ld a,b
  or c
  jr z,.put
  dec bc
  pop af
  jr .byte

.put:
  pop af
  and $7F
  cp 32
  jr nc,.cell
  ld a,' '

.cell:
  ld (de),a
  inc de
  push hl
  ld hl,Cells+80
  or a
  sbc hl,de
  pop hl
  jr nz,.byte
  call vNext

.send:
  pop bc
  push hl
  push bc
  ld d,c
  ld e,0
  ld hl,Cells
  ld a,(Width)
  ld b,a
  call SVROW
  pop bc
  pop hl
  inc c
  ld a,(Height)
  cp c
  jr nz,.line

vKeys:
  call vKey
  jr z,vKeys
  cp 13
  jp z,vAccept
  cp ' '
  jr z,vPgDn
  cp 27
  jr nz,vKeys
  call vKey
  jp z,vCancel
  cp '['
  jr nz,vKeys
  call vKey
  ld b,1
  cp 'H'
  jr z,vFirst
  cp 'F'
  jr z,vLast
  cp '1'
  jr nz,vArrow
  call vKey
  cp ';'
  jr nz,vKeys
  call vKey
  cp '5'
  jr nz,vKeys
  call vKey
  ld hl,Height
  ld b,(hl)

vArrow:
  cp 'C'
  jp z,vRight
  cp 'D'
  jp z,vLeft
  cp 'B'
  jr z,vDown
  cp 'A'
  jr nz,vKeys
  jr vUp

vFirst:
  ld b,0         ; until start
  jr vUp

vLast:
  ld b,0         ; until end
  jr vDown

vPgDn:
  ld hl,Height
  ld b,(hl)

; C tracks the cursor row on screen.
; Only scroll when crossing an edge.
; B=0 means move to the boundary.

vDown:
  ld a,(Row)
  ld c,a
  ld hl,(Current)

.more:
  call vNext
  jr z,vMoved
  ld (Current),hl
  push hl
  ld hl,(Index)
  inc hl
  ld (Index),hl
  inc c
  ld a,(Window)
  cp c
  jr nz,.inside
  dec c
  ld hl,(Top)
  call vNext
  ld (Top),hl

.inside:
  pop hl
  ld a,b
  or a
  jr z,.more
  djnz .more
  jr vMoved

vUp:
  ld a,(Row)
  ld c,a
  ld hl,(Current)

.more:
  call vPrev
  jr c,vMoved
  ld (Current),hl
  ld de,(Index)
  dec de
  ld (Index),de
  ld a,c
  or a
  jr nz,.inside
  ld (Top),hl
  inc c

.inside:
  dec c
  ld a,b
  or a
  jr z,.more
  djnz .more

vMoved:
  ld hl,(Top)
  ld de,(Painted)
  or a
  sbc hl,de
  jr z,.same
  ld a,c
  ld (Row),a
  jp vPaint

.same:
  ld a,(Row)
  cp c
  jp z,vKeys
  push bc
  ld a,' '
  call vMark
  pop bc
  ld a,c
  ld (Row),a
  ld a,vPointer
  call vMark
  jp vKeys


vMark:
  ld (Cells),a
  ld de,(Gutter) ; Row follows gutter
  ld e,0
  ld hl,Cells
  ld b,1
  jp SVROW

; End of buffer. Keep all pairs.

vAtend:
  push de
  ld de,(Limit)
  or a
  sbc hl,de
  add hl,de
  pop de
  ret

vNext:
  call vAtend
  ret z
  ld a,(hl)
  inc hl
  cp 10
  jr nz,vNext
  jr vAtend

vPrev:
  ld de,(Base)
  or a
  sbc hl,de
  add hl,de
  scf
  ret z
  dec hl         ; preceding LF

.back:
  or a
  sbc hl,de
  add hl,de
  jr z,.start
  dec hl
  ld a,(hl)
  cp 10
  jr nz,.back
  inc hl

.start:
  or a
  ret

vLeft:
  ld hl,(Shift)
  ld a,h
  or l
  jp z,vKeys
  dec hl
  dec b
  jr z,vPan
  ld hl,0
  jr vPan

; Count displayed columns, including
; spaces up to the next tab stop.

vRight:
  ld hl,(Current)
  ld de,0
  xor a
  ld (TabCol),a

.count:
  call vRead
  jr c,.width
  inc de
  ld a,d
  or e
  jr nz,.count
  dec de         ; saturate at 65535

.width:
  ex de,hl
  ld de,(Width)
  ld a,e
  sub d
  ld e,a
  ld d,0
  or a
  sbc hl,de
  jp c,vKeys
  ld de,(Shift)
  or a
  sbc hl,de
  jp c,vKeys
  jp z,vKeys
  add hl,de
  dec b
  jr nz,vPan
  ex de,hl
  inc hl

vPan:
  ld (Shift),hl
  jp vPaint

; Return one cell, carry at LF or end.
; Stay on a tab until column 8n.

vRead:
  call vAtend
  scf
  ret z
  ld a,(hl)
  inc hl
  cp 10
  scf
  ret z
  cp 13
  jr z,vRead
  push hl
  ld hl,TabCol
  inc (hl)
  pop hl
  cp 9
  jr z,.tab
  or a
  ret

.tab:
  ld a,(TabCol)
  and 7
  jr z,.space
  dec hl

.space:
  ld a,' '
  ret

vKey:
  ld e,$FF
  ld c,6
  call BDOS
  or a
  ret

vCls:
  ld de,ViewCls
  ld c,9
  jp BDOS

vAccept:
; Modifier sampled with Enter.
  ld a,(KBSTR+4)
  push af
  call vCls
  pop af
  ld bc,(Index)
  ld hl,(Current)
  or a
  ret

vCancel:
  call vCls
  scf
  ret

; One keystroke in a scrolling field.
; HL: capacity, length, cursor, text.
; DE: width on entry, cells on return.
; B: key. No console or global state.

svEdit:
  ld a,(de)
  or a
  jp z,HWBAD
  ld a,(hl)
  inc hl
  cp (hl)
  jp c,HWBAD
  ld c,(hl)
  inc hl
  ld a,c
  cp (hl)
  jp c,HWBAD
  push de
  ld a,b
  cp $82
  jr z,.right
  cp $83
  jr z,.left
  cp 8
  jr z,.rub
  cp 127
  jr z,.rub
  jr nc,.show
  cp ' '
  jr c,.show

; Make room, carrying each displaced
; byte into the next cell.

  dec hl
  dec hl
  ld a,(hl)
  inc hl
  cp c
  inc hl
  jr z,.show
  dec hl
  inc (hl)
  inc hl
  ld a,c
  sub (hl)
  ld d,b
  ld b,a
  ld a,(hl)
  inc (hl)
  push hl
  call .at
  ld a,b
  or a
  jr z,.last

.put:
  ld a,(hl)
  ld (hl),d
  ld d,a
  inc hl
  djnz .put

.last:
  ld (hl),d
  pop hl
  inc c
  jr .show

.right:
  ld a,c
  cp (hl)
  jr z,.show
  inc (hl)
  jr .show

.left:
  ld a,(hl)
  or a
  jr z,.show
  dec (hl)
  jr .show

; Move the suffix over the byte
; immediately before the cursor.

.rub:
  ld a,(hl)
  or a
  jr z,.show
  dec (hl)
  dec hl
  dec (hl)
  inc hl
  dec c
  ld a,c
  sub (hl)
  jr z,.show
  push hl
  push bc
  ld c,a
  ld b,0
  ld a,(hl)
  call .at
  ld d,h
  ld e,l
  inc hl
  ldir
  pop bc
  pop hl

; B cells left, C bytes after cursor.
; Reserve nine cells on the right
; while editing inside a long line.
; Narrow fields reserve half instead.

.show:
  pop de
  ld a,(de)
  ld b,a
  ld a,c
  sub (hl)
  ld c,a
  ld a,b
  jr z,.room
  cp 17
  jr nc,.wide
  srl a
  jr nc,.room
  inc a
  jr .room

.wide:
  sub 9

.room:
  dec a
  cp (hl)
  jr c,.clip
  ld a,(hl)

.clip:
  push bc
  ld b,a
  ld a,(hl)
  sub b
  call .at
  ld a,b
  pop bc
  or a
  jr z,.mark

.before:
  push bc
  ldi
  pop bc
  dec b
  dec a
  jr nz,.before

.mark:
  ld a,'_'
  ld (de),a
  inc de
  dec b
  jr z,.done

.after:
  ld a,c
  or a
  ld a,' '
  jr z,.cell
  ld a,(hl)
  inc hl
  dec c

.cell:
  ld (de),a
  inc de
  djnz .after

.done:
  xor a
  ret

; HL at the cursor count. Index A
; from the first byte of text.

.at:
  inc hl
  add a,l
  ld l,a
  ret nc
  inc h
  ret

; A shell prompt on a local display.
; Keep the prompt at the left. The
; loader is idle here, so reuse the
; viewer's width, column and row data.

shField:
  ld a,(VCOL)
  ld (Gutter),a
  ld b,a
  ld a,(VWID)
  sub b
  jp c,linWrap
  jp z,linWrap
  ld (Width),a
  call linSeed
  jr nz,.seed
  ld (CMDLEN),a
  jr .read

.seed:
  dec a
  call nz,.end

.paint:
  xor a

.key:
  ld b,a
  call fieldKey
  call fieldOut

.read:
  call LINKEY
  cp CR
  jr z,.take
  cp LF
  jr z,.take
  cp ESC
  jr z,.drop
  cp CTRLC
  jr nz,.move
  ld a,(CMDLEN)
  or a
  jp z,CHDROP
  jr .read

.move:
  cp $C1         ; Up or Down
  jr z,.recall
  cp $C2
  jr z,.recall
  cp $C3         ; Right or Left
  jr c,.ascii
  cp $C5
  jr nc,.read
  sub $41
  jr .key

.ascii:
  cp TAB
  jr nz,.key
  ld a,SPACE
  jr .key

.recall:
  ld c,a
  call linHist
  call .end
  jr .paint

.end:
  ld a,(CMDLEN)
  ld (LINPOS),a
  ret

.drop:
  xor a
  ld (CMDLEN),a

; Erase the underscore at the end of
; the visible text. LINEND echoes CR
; and saves the original full line.

.take:
  call .end
  ld b,0
  call fieldKey
  ld a,(Width)
  dec a
  ld hl,CMDLEN
  cp (hl)
  jr c,.clip
  ld a,(hl)

.clip:
  ld hl,Cells
  ld e,a
  ld d,0
  add hl,de
  ld (hl),SPACE
  call fieldOut
  ld hl,LINPOS
  push hl        ; LINEND drops it
  jp LINEND

; Temporarily slide the two header
; bytes left to fit the cursor byte.
; Restore the script flag and BDOS
; layout before any I/O or key wait.

fieldKey:
  ld a,(Width)
  ld de,Cells
  ld (de),a
  ld hl,(SOPEN)  ; H capacity, L flag
  push hl
  ld a,h
  ld (SOPEN),a
  ld a,(CMDLEN)
  ld (CMDBUF),a
  ld a,(LINPOS)
  ld (CMDLEN),a
  ld hl,SOPEN
  call svEdit
  ld a,(CMDLEN)
  ld (LINPOS),a
  ld a,(CMDBUF)
  ld (CMDLEN),a
  pop hl
  ld (SOPEN),hl
  ret

fieldOut:
  ld a,(VROW)
  ld d,a
  ld a,(Gutter)
  ld e,a
  ld a,(Width)
  ld b,a
  ld hl,Cells
  jp SVROW
