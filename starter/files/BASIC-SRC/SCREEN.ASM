; The page is rows 2 to Height. Rows
; from Stale down are out of date, and
; Stale is past Height once all are
; drawn. The cursor row is always
; current, so a key can be handled with
; the rest of the page still to draw.

; Draw the title, then the page. Reset
; what a program may have left: a scroll
; region, reverse video and the console.
; TN_ROW draws rows from ABI 6.12 if
; this call, placing the cursor at the
; home cell, succeeds. Serial, a claimed
; VDP or an earlier ROM uses function 6.
pShow:
  ld de,Region
  call edMsg
  ld a,($C007)   ; ABIMIN
  ld bc,31       ; no cells
  ld d,b
  ld e,b
  cp 12
  call nc,$BF40
  ccf
  sbc a,a        ; FFh if it draws
  ld (RowOn),a
  call pHead

; Every row is out of date. The top row
; stays while the cursor is on its page.
pPage:
  ld sp,EdStkTop
  call pTop
  call pRange
  ld hl,2        ; and Some is 0
  ld (Stale),hl

; Redraw the cursor row if its window
; moved, then place the cursor.
pRedraw:
  call pRowOut
pPlace:
  call pWin
  ld hl,HShift
  cp (hl)
  jr nz,pRedraw
  call pPos

; Draw the next stale row, if any, then
; look for a key. A key waits for the
; row in hand and no longer. A row that
; scrolled in is drawn before the poll
; that shows it. The cursor is placed
; again after the last row.
pWait:
  ld a,(Height)
  ld hl,Stale
  cp (hl)
  jr nc,pStep
  ld a,(Asking)
  or a
  jp nz,pChoose
  call edKey

; The first key after a save puts the
; title back.
pTyped:
  ld hl,Noted
  bit 0,(hl)
  jr z,pKey
  ld (hl),0
  push af
  call pHead
  call pWin
  call pPos
  pop af

; A key the editor does not use changes
; nothing. Any other but an escape
; sequence drops the preferred column.
; The row commands after Return in
; Keys commit a changed row first.
pKey:
  cp 27
  jp z,edEsc
  ld b,KeyTotal
  cp 32
  jr c,pControl
  ld de,pInsert
  cp 127
  jr c,pCommand
  jr pUnused
pControl:
  ld hl,Keys
pLookUp:
  cp (hl)
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  jr z,pCommand
  djnz pLookUp
pUnused:
  jr pWait
pCommand:
  ld hl,WantCol
  ld (hl),255
  push de
  ld c,a
  ld a,b
  sub 4
  cp 7
  ld a,c
  jp c,pFlush    ; then the command
  ret

pStep:
  ld b,(hl)
  inc (hl)
  ld a,b
  ld (PRow),a
  ld a,(Row)
  cp b
  jr z,pSkip     ; already drawn
  ld hl,(PkTop)
  dec b
  jr pWalkIn
pWalk:
  call pNextRow
  jr z,pPast
pWalkIn:
  djnz pWalk
  ld a,(Some)
  or a
  jr z,pOther
  call pInSel
  jr nc,pSkip
pOther:
  push hl
  call pkExpand
  pop bc
  ld a,e
  sub LOW(PkLine)
  ld hl,PkLine
  ld de,0
  call pRowTo
  ld a,(Height)
  ld hl,Stale
  cp (hl)
  jp c,pPlace    ; the last
  ld a,(Asking)  ; asks when done
  or a
  jp nz,pWait
  call rawPoll
  or a
  jp z,pWait

; The key stops a paint of selected rows
; alone, as it may move the records.
  ld hl,Some
  ld (hl),0
  jp pTyped

; A row left as it is sends nothing. The
; cursor goes back after the last row.
pSkip:
  ld a,(PRow)
  ld hl,Height
  cp (hl)
  jp nz,pWait
  jp pPlace

; Clear the rows after the last.
pPast:
  ld a,(PRow)
  ld e,0
  call pAtRow
  ld de,Below
  call edMsg
  ld a,(Height)
  inc a
  ld (Stale),a
  jp pPlace

; Draw the cursor row from the draft or
; its record, or from the text at HL,
; setting Len and HShift.
pRowOut:
  call pText
pRowAt:
  push hl
  ld bc,256
  ld a,13
  cpir           ; the CR
  ld a,255
  sub c
  pop hl
  call pFitLen
  call pWin
  ld (HShift),a
  ld e,a
  ld d,0
  ld a,(Row)
  ld (PRow),a
  ld bc,(Cursor)
  ld a,(Len)

; Draw row PRow from column DE of the
; text at HL, of length A, whose record
; is at BC. Note the length.
pRowTo:
  push bc
  ld b,a
  ld a,(PRow)
  push hl
  call pSlot
  ld (hl),b
  pop hl
  add hl,de
  ex (sp),hl
  call pMark
  pop hl

; Draw the text at HL on screen row PRow
; to its CR, cut to Width, a tab as a
; space. A is 80h for a selected row.
; TN_ROW writes the whole row with bit 7
; set on the text and spaces after it.
; Function 6 starts at column From.
pDraw:
  ld c,a         ; the reverse bit
  ld a,(Width)
  ld b,a
  ld a,(RowOn)
  or a
  jr nz,pCells
  push hl
  ld hl,From
  ld e,(hl)
  ld (hl),a
  ld d,a
  pop hl
  add hl,de
  ld a,b
  sub e
  ld b,a
  push hl
  push bc
  ld a,(PRow)
  call pAtRow
  pop bc
  pop hl
  ld de,Erase
  call edMsg
  ld a,c
  or a
  ld de,Reverse
  call nz,edMsg
pChar:
  call pByte
  jr z,pUnmark
  call pOut
  djnz pChar
pUnmark:
  ld a,c
  or a
  ret z
  ld de,Normal
  jp edMsg

; The cells go to PkLine, where the text
; may already lie: each byte is read
; before its cell is written. B+1
; spaces then reach the last column.
pCells:
  ld de,PkLine
  push de
pCell:
  call pByte
  jr z,pPad
  or c
  ld (de),a
  inc de
  djnz pCell
pPad:
  inc b
  ld a,' '
pPadCh:
  ld (de),a
  inc de
  djnz pPadCh
  pop hl
  ld e,b         ; column 0
  dec b          ; cut at the edge

  ld a,(PRow)
  ld d,a

; TN_ROW: B cells from HL on row D from
; column E. Only a program can change
; what pShow found.
pRowSvc:
  dec d
  ld c,31
  jp $BF40

; The byte at HL as a cell, a tab as a
; space, and HL past it. Z at the CR.
pByte:
  ld a,(hl)
  inc hl
  cp 13
  ret z
  cp 9
  ret nz
  add a,' '-9    ; NZ
  ret

; Place the cursor at column E from 0
; of screen row Row, or row A at pAtRow.
pPos:
  ld a,(Row)
pAtRow:
  ld d,a
  ld b,0
  ld a,(RowOn)
  or a
  jr nz,pRowSvc
  ld a,d
  ld (PRow),a
  ld a,e
  inc a
  jp edPos

; A window start and E screen column
; for Pos. The window moves by half.
pWin:
  ld a,(Width)
  ld b,a
  ld a,(Pos)
  ld d,a
pWinCol:
  cp b
  jr c,pWinEnd
  ld c,b
  srl c
  sub c
  jr pWinCol
pWinEnd:
  ld e,a
  ld a,d
  sub e
  ret

; Keep the top row when the cursor is
; within a page of it, with Z. Open and
; returns set PkTop to FFFFh. Centring
; returns NZ.
pTop:
  ld hl,(Cursor)
  ld de,(PkTop)
  or a
  sbc hl,de
  jr c,pCentre
  ex de,hl
  ld a,(Height)
  dec a
  ld b,a
  ld c,2
pOnPage:
  ld de,(Cursor)
  or a
  sbc hl,de
  add hl,de
  jr z,pRowIs
  call rowAfter
  inc c
  djnz pOnPage
pCentre:
  ld hl,(Cursor)
  ld a,(Height)
  dec a
  srl a
  ld b,a
  ld c,2
pUpPage:
  push bc
  call pPrior
  pop bc
  jr z,pFirst
  inc c
  djnz pUpPage
pFirst:
  ld (PkTop),hl
  or h
pRowIs:
  ld a,c
  ld (Row),a
  ret

; Clear the title row in normal video,
; then take Width and Height from the
; console, one column short of the last.
pTitle:
  ld de,PkHead
  call edMsg
  ld c,0
  call $BF40
  ld a,h
  ld (Console),a
  or a
  jr nz,pSize
  ld hl,$1850
; PkLens has room for 24 rows.
pSize:
  ld a,24
  cp h
  jr nc,pSizeOk
  ld h,a
pSizeOk:
  dec l
  ld (Width),hl
  ret

; The title: column 1 for the change
; mark, the name, then each part of the
; key hints that still fits the width.
; After a save or for a new file, say
; so instead.
pHead:
  ld a,(Noted)
  or a
  jr z,pTitled
  ld de,SavedMsg
  dec a
  jr z,pSaid
  ld de,NewMsg
pSaid:
  call pNote
  ld de,DocName
  jr pNoteCh
pTitled:
  call pTitle
  ld a,(Dirty)
  or a
  ld a,' '
  jr z,pFlag
  ld a,'*'
pFlag:
  call pOut
  ld de,DocName
  call edMsg     ; DE at its '$'
  ld a,e
  sub LOW(DocName-1)
  ld c,a         ; the columns used
  ld de,Header
pHint:
  ld a,(de)
  or a
  ret z
  add a,c
  ld c,a
  ld a,(Width)
  cp c
  ret c
  inc de
  call edMsg
  inc de
  jr pHint

; The first change marks the title.
pStar:
  ld de,Star
  jp edMsg

; Write the message at DE on the title
; row, cut to the width. B is left as
; the columns still free.
pNote:
  push de
  call pTitle    ; L the width
  ld b,l
  pop de
pNoteCh:
  ld a,(de)
  cp '$'
  ret z
  call pOut
  inc de
  djnz pNoteCh
  ret

; Look for a key during long work. BDOS
; function 11 keeps one for the next
; read. Only AF changes.
pLook:
  push hl
  push de
  push bc
  ld c,11
  jr pCall5

; Write A. Only AF changes.
pOut:
  push hl
  push de
  push bc
  ld e,a
  ld c,6
pCall5:
  call 5
  pop bc
  pop de
  pop hl
  ret

; Read the key that dismisses a message
; and drain an escape sequence to its
; final byte.
pDismiss:
  call edFresh
  cp 27
  ret nz
pDrain:
  call edMore
  cp '@'
  jr c,pDrain
  cp '['
  jr z,pDrain
  cp 'O'
  jr z,pDrain
  ret

; HL at the length of screen row A.
pSlot:
  ld hl,PkLens-2
  add a,l
  ld l,a
  ret nc
  inc h
  ret

; Up and Down keep the preferred column.
; Every other arrow key resets it.
edArrow:
  ld b,a         ; NavKey
  cp 'C'
  jp c,pTravel
  ld hl,WantCol
  ld (hl),255
  ld a,(KeyArg)
  cp 5
  ld a,b
  jr c,pNormal
  cp 'D'
  jr z,pHome
  cp 'C'
  jr z,pLast
  jp pEscape
pNormal:
  cp 'C'
  jr z,pRight
  cp 'D'
  jr z,pLeft
  jp pEscape
pHome:
  xor a
  jr pAt
pLast:
  ld a,(Len)
  jr pAt
pLeft:
  ld a,(Pos)
  or a
  jr z,pAcrossL
  dec a
  jr pAt
pRight:
  ld a,(Len)
  ld b,a
  ld a,(Pos)
  cp b
  jr z,pAcrossR
  inc a

%include "MOVE.ASM"
