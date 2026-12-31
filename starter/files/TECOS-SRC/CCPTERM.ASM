; Older programs call 19 to write E.
; Never pause or report cancellation.

pgPut:
  call PUTCHAR
  or a
  ret

; TN_VIEW takes [HL,DE), LF or
; CR LF lines. Mode 2 may mark
; writable rows. Mode 3 is mode 2 with
; its position in the 9 bytes before HL.
; Enter returns a row
; number in BC and its address in HL.
; Esc returns carry. Text has no
; marker. It uses the whole width.

vPointer  EQU   '>'
ViewLen   EQU   9

svView:
  ld a,(SVCBSY)  ; loader owns LOADBUF
  or a
  scf
  ret nz
  ld a,b
  cp 4
  ccf
  ret c
  ld (ViewMode),a
  cp 1           ; lists: one gutter
  sbc a,a
  inc a
  ld c,a
  ld (Base),hl
  ld (Top),hl
  ld (Current),hl
  ld (Limit),de
  or a
  sbc hl,de
  ccf
  ret c
  ld hl,Index    ; zero Index..HintKey
  ld b,12
  xor a

.clr:
  ld (hl),a
  inc hl
  djnz .clr
  ld hl,(VWID)
  call VTOWN
  scf
  ret nz
  ld a,h
  cp 2
  ret c
  dec a          ; leave the last row
  ld h,c         ; L=Width, H=Gutter
  ld (Width),hl
  ld l,a         ; L=Height, H=Window
  ld h,a
  dec c          ; Z when Gutter=1
  jr z,.list
  ld h,1

.list:
  ld (Height),hl
  call vCls
  ld a,(ViewMode)
  sub 2
  jr c,vPaint
  jr z,.skip     ; mode 2

; A kept position has Top's high byte.

  call vPlace
  inc hl
  ld a,(hl)
  dec hl
  or a
  jr z,.skip
  ld de,Top
  ldir
  jr vPaint

.skip:
  ld b,1         ; skip volume heading
  ld hl,(Base)
  ld a,(hl)
  cp 13          ; leading CR skips
  jp z,vDown

; Paint each visible line once. HL
; advances to the next line or Limit.

vPaint:
  ld hl,(Top)
  ld (Painted),hl
  ld c,0

.line:
  ld de,Cells
  push de
  ld b,80
  ld a,' '

.clr:
  ld (de),a
  inc de
  djnz .clr
  pop de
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

; In an 80-cell span the low byte
; reaches this value exactly once.

  ld a,e
  cp LOW(Cells+80)
  jr nz,.byte
  call vNext

.send:
  pop bc
  push hl
  push bc
  ld d,c
  ld a,(Width)
  ld b,a
  call vRow0
  pop bc
  pop hl
  inc c
  ld a,(Height)
  cp c
  jr nz,.line
  jp vDone

; ESC O P/Q/R/S gives Fn+1/2/3/4.

vShort:
  call vKey
  sub 'P'
  cp 4
  jr nc,vKeys
  add a,'1'
  jr vAction

; ESC [ 1 5/7/9 ~ gives Fn+5/6/8.

vLong:
  cp '5'
  jr z,.tail
  cp '7'
  jr z,.lower
  cp '9'
  jr nz,vKeys

.lower:
  dec a

.tail:
  push af
  call vKey
  pop bc         ; B = saved action key
  cp '~'
  jr nz,vKeys
  ld a,b

vAction:
  ld hl,ViewMode
  bit 1,(hl)
  jr z,vKeys
  jr vReturn

; Mode 3 ignores Enter on totals.

vAccept:
  ld hl,(HintKey)   ; H=ViewMode
  bit 1,h
  jr z,.take
  ld a,l
  cp LOW(vReadKey)
  jr z,vKeys

.take:
  ld a,(KBSTR+4)    ; Enter modifier

vReturn:
  push af
  call vClose
  pop af
  ld bc,(Index)
  ld hl,(Current)
  or a
  ret

vCancel:
  call vClose
  scf
  ret

vKeys:
  call vKey
  jr z,vKeys
  cp 9
  jr z,vAction   ; Tab in DIR
  cp 13
  jr z,vAccept
  cp ' '
  jr z,vSpace
  cp 27
  jr nz,vKeys
  call vKey
  jr z,vCancel
  cp 'O'
  jr z,vShort
  cp '['
  jr nz,vKeys
  call vKey
  ld b,0         ; move to boundary
  cp 'H'
  jp z,vUp
  cp 'F'
  jr z,vDown
  inc b          ; single step
  cp '1'
  jr nz,vArrow
  call vKey
  cp ';'
  jr nz,vLong
  call vKey
  cp '2'
  jr z,vRange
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

; Shift marks the row being left.
; Space toggles and advances. Only
; tagged file rows have a mark cell.

vRange:
  call vKey
  sub 'A'
  cp 2
  jr nc,vKeys
  inc a
  ld c,a         ; 1 up, 2 down
  jr vToggle

vSpace:
  ld c,0

vToggle:
  ld a,(ViewMode)
  bit 1,a
  jr nz,.file
  ld a,c
  or a
  jr nz,vKeys
  jr vPgDn

.file:
  ld hl,(Current)
  bit 7,(hl)
  jr z,.move
  ld de,12
  add hl,de
  ld a,c
  or a
  ld a,'*'
  jr nz,.set
  ld a,(hl)
  xor 10         ; space <-> '*'

.set:
  ld (hl),a
  ld (Painted),hl   ; mark differs

.move:
  ld b,1
  ld a,c
  dec a
  jr z,vUp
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
  ld a,(Row)
  ld d,a
  ld a,c
  ld (Row),a
  jp nz,vPaint
  cp d
  jr z,vDone
  push bc
  ld a,' '
  call vMark
  pop bc
  ld d,c
  ld a,vPointer
  call vMark

vDone:
  call vHint
  jp vKeys

; Draw the last row only when it needs
; other text. Mode 3 names the action
; of the volume heading, a file and
; the totals.

vHint:
  ld a,(ViewMode)
  or a
  jr z,.read
  cp 3
  jr nz,.pick
  ld hl,(Index)
  ld a,h
  or l
  ld hl,vVolKey
  jr z,.draw
  ld hl,(Current)
  bit 7,(hl)
  ld hl,vFileKey
  jr nz,.draw

.read:
  ld hl,vReadKey
  jr .draw

.pick:
  ld hl,vPickKey

.draw:
  ld a,(HintKey)
  cp l
  ret z
  ld a,l
  ld (HintKey),a
  ld a,(Height)
  ld d,a
  ld e,0
  ld b,20
  jp SVROW

vMark:
  ld (Cells),a
  ld b,1

vRow0:
  ld e,0
  ld hl,Cells
  jp SVROW

; End of buffer. Keep all pairs.

vAtend:
  ld a,(Limit)
  cp l
  ret nz
  ld a,(Limit+1)
  cp h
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
  ret z
  dec hl
  ld a,(hl)
  cp 10
  jr nz,.back
  inc hl
  ret

vLeft:
  ld hl,(Shift)
  ld a,h
  or l
  jp z,vDone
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
  ld hl,(Width)  ; L=Width, H=Gutter
  ld a,l
  sub h
  ld l,a
  ld h,0
  ex de,hl
  or a
  sbc hl,de
  jp c,vDone
  ld de,(Shift)
  scf
  sbc hl,de
  jp c,vDone
  dec b
  jr nz,.max
  ld h,b
  ld l,b

.max:
  add hl,de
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
  cp 9
  jr nz,.char
  ld a,(hl)
  pop hl
  and 7
  jr z,.space
  dec hl

.space:
  ld a,' '
  ret

.char:
  pop hl
  or a
  ret

vKey:
  ld e,$FF
  ld c,6
  call BDOS
  or a
  ret

; The caller's nine bytes, for LDIR.

vPlace:
  ld hl,(Base)
  ld bc,-ViewLen
  add hl,bc
  ld bc,ViewLen
  ret

; Give a mode 3 caller its position.

vClose:
  ld a,(ViewMode)
  cp 3
  jr nz,vCls
  call vPlace
  ex de,hl
  ld hl,Top
  ldir

vCls:
  ld de,ViewCls
  ld c,9
  jp BDOS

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
  inc a
  ld b,a
  ld a,(hl)
  inc (hl)
  push hl
  call .at

.put:
  ld a,(hl)
  ld (hl),d
  ld d,a
  inc hl
  djnz .put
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
  ld b,a
  ld a,(hl)
  call .at

.mv:
  inc hl
  ld a,(hl)
  dec hl
  ld (hl),a
  inc hl
  djnz .mv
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
  inc a
  srl a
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
  ld b,a
  ld a,(VWID)
  scf
  sbc a,b
  jp c,linWrap
  inc a
  ld h,b
  ld l,a
  ld (Width),hl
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
  jr c,.ascii
  cp $C3
  jr c,.recall
  cp $C5         ; Right or Left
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
  ld a,(CMDLEN)
  ld l,h
  ld h,a
  ld (SOPEN),hl
  ld a,(LINPOS)
  ld (CMDLEN),a
  ld hl,SOPEN
  call svEdit
  ld hl,(CMDBUF)
  ld a,l
  ld (CMDLEN),a
  ld a,h
  ld (LINPOS),a
  pop hl
  ld (SOPEN),hl
  ret

fieldOut:
  ld hl,(Width)  ; L=Width, H=Gutter
  ld b,l
  ld e,h
  ld a,(VROW)
  ld d,a
  ld hl,Cells
  jp SVROW

vReadKey: DB    "Up/Dn scroll Esc end"
vPickKey: DB    "Enter OK    Esc back"
vVolKey:  DB    "Enter: change volume"
vFileKey: DB    "Fn+1 Help   Esc Exit"
