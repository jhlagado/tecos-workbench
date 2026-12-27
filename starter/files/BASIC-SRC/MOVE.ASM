; Move within the row, clearing any
; selection.
pAt:
  ld (Pos),a
  ld a,(KeyArg)
  bit 1,a        ; Shift (2 or 6)
  jr z,pPlain
  call pFlush
  call pAnchor
  jp pPage
pPlain:
  ld hl,(Anchor)
  ld a,h
  or l
  jp z,pPlace
  call pClear
  jp pRedraw

; Crossing a row end moves as Up or
; Down would, to the end or the start
; as the preferred column.
pAcrossL:
  ld hl,(Cursor)
  call pPrior
  jr z,pHome
  ld a,255
  ld b,'A'
  jr pAcross
pAcrossR:
  ld hl,(Cursor)
  call pNextRow
  jr z,pLast
  xor a
  ld b,'B'
pAcross:
  ld (WantCol),a
  ld a,b
  ld (NavKey),a
  jr pWant

; Vertical moves keep WantCol. A plain
; step with nothing selected, changed or
; shifted moves only the cursor. Pos
; changes only once a commit succeeds.
pTravel:
  ld hl,WantCol
  ld a,(hl)
  inc a
  jr nz,pWant
  ld a,(Pos)
  ld (hl),a
pWant:
  ld a,(KeyArg)
  ld hl,(Anchor)
  or h
  or l
  ld hl,Changed
  or (hl)
  ld hl,HShift
  or (hl)
  jr z,pFrom

; Commit, and leave a shifted row at
; offset 0. A plain step then clears a
; selection.
  call pFlush
  ld a,(KeyArg)
  cp 5
  jp nc,pPaged
  or a
  push af
  call pUnshift
  pop af
  jr nz,pExtend
  call pClear
  jr z,pFrom
  jr pForce

; A Shift step sets the anchor if none
; is set. Stepping back into the
; selection redraws the row being left
; and any other step the row reached.
pExtend:
  ld hl,(Anchor)
  ld a,h
  or l
  jr nz,pMarked
  ld hl,(Cursor)
  ld (Anchor),hl
  call pRange
  call pRowOut
pMarked:
  ld hl,(Cursor)
  ld b,1
  call pSteps
  dec b
  jr z,pFrom     ; cannot move
  call pInSel
  push af
  ex de,hl
  call pSpan     ; with the row ahead
  pop af
  jr nc,pForce
  call pRowOut
  jr pFrom

; No window starts at 255, so pPlace
; will draw the cursor row.
pForce:
  ld a,255
  ld (HShift),a

; Step. At a page edge scroll one row
; below the title and draw the new row.
pFrom:
  ld a,(WantCol)
  ld (Pos),a
  ld hl,(Cursor)
  ld a,(NavKey)
  cp 'A'
  jr z,pVUp
  call pNextRow
  jr z,pVStay
  ld (Cursor),hl
  ld a,(Height)
  ld hl,Row
  cp (hl)
  jr z,pScrUp
  inc (hl)
  jr pVRow
pVUp:
  call pPrior
  jr z,pVStay
  ld (Cursor),hl
  ld hl,Row
  ld a,2
  cp (hl)
  jr z,pScrDn
  dec (hl)
pVRow:
  ld a,(hl)
  ld hl,Stale
  cp (hl)        ; no length yet
  jp nc,pRedraw
  call pSlot
  ld a,(hl)
  call pFitLen
  jp pPlace
pVStay:
  ld a,(Len)
  call pFitLen
  jp pPlace

; Bring a row in at the bottom or top.
pScrUp:
  ld hl,(PkTop)
  call rowAfter
  ld (PkTop),hl
  ld a,2

; Remove screen row A. What came up from
; below leaves the last row stale.
pClose:
  ld b,'M'
  call pShift
  ldir
  ld hl,Stale
  ld a,(hl)
  cp 3
  jr c,pMoved
  dec (hl)
  inc hl
  ld (hl),0      ; Some
pMoved:
  jp pRedraw
pScrDn:
  ld hl,(Cursor)
  ld (PkTop),hl
  ld a,2

; Open an empty row at screen row A.
pOpen:
  ld b,'L'
  call pShift
  add hl,bc
  dec hl
  ld d,h
  ld e,l
  dec hl
  lddr
  jr pMoved

; Send ESC [ and B at screen row A. DE
; is left at the row's length, HL at the
; next and BC as 23, enough for a move
; from any row. PkLens has room for it.
pShift:
  ld (PRow),a
  push bc
  ld e,0
  call pAtRow
  ld de,EscSeq
  call edMsg
  pop af         ; B, the letter
  call pOut
  ld a,(PRow)
  call pSlot
  ld d,h
  ld e,l
  inc hl
  ld bc,23
  ret

; Fresh address binding, no unlink.
; Commits leave unused names for Run,
; swept before rebinding needs room.
pRun:
  ld a,(Unswept)
  or a
  call nz,pkSweep
  call pClear
  call pBind
  call lklink
  or a
  jp nz,pLinkErr
; The clipboard and the loader's stack
; go over the row index.
  ld (PkIndexV),a

; The clipboard waits below the names and
; the strings start below it. If it clears
; what KeepTop bounds, the editor stays in
; memory during the run, below the cells.
; If not, they start above the stack.
  call pClipLen
  ld hl,(MemTop)
  sbc hl,bc
  push hl
  ld de,KeepTop
  sbc hl,de
  ld hl,KeepAt+SwapLen
  jr nc,pStart
  ld hl,RunFoot
pStart:
  ld (ClipAt),hl

; The cells must fit below the clipboard.
; The arrays, the frames and the strings
; share what is left.
  call pVars
  inc hl         ; zeroing them passes
  inc hl         ; the end by one or two
  pop de
  push de
  ex de,hl
  sbc hl,de
  jp c,pNoRoom

; A changed program is saved before a run
; without the editor in memory, as the card
; may fail before the run ends. If it is
; not saved, it does not run.
  ld a,(ClipAt+1)
  cp HIGH(RunFoot)
  ld a,(Dirty)
  call z,pRunSave
  call pClipLen
  pop de
  ld (Clip),de
  ld hl,(Base)
  call pMove

; Set the variables here, as the editor
; has the room for it.
  ld hl,RunVars
  ld de,RunVars+1
  ld bc,VarsLen-1
  ld (hl),0
  ldir
  ld h,b
  ld l,b         ; BC is 0
  ld (RT_COL),hl
  ld (FaultNo),hl
  ld a,l
  ld (errCode),a
  inc a
  ld (Running),a
  ld a,16
  ld (BrCount),a
  call pVars
  ld (VarBase),de
  ld (StrBase),bc
  ld (Varend),hl
  push hl
  or a
  sbc hl,de
  inc hl
  ld (CellLen),hl
  pop hl
  push hl
  sbc hl,bc
  ld (StrLen),hl
  ld hl,VStk
  ld (RT_CTX+8),hl
  pop de         ; the end of the cells

; The frames take 512 bytes, or 1,024 if
; 8 KB are free, or all there is.
  ld hl,(Clip)
  ld (RT_CTX+12),hl
  or a
  sbc hl,de
  ld bc,512
  ld a,h
  cp 32
  jr c,pFrames
  ld b,4
pFrames:
  or a
  sbc hl,bc
  ld hl,(Clip)
  jr c,pFramed
  ex de,hl
  add hl,bc
pFramed:
  ld (RT_CTX+10),hl
  ld (RT_CTX+20),hl
  ld (RT_CTX+6),hl

; The interpreter waits in memory, or the
; card has it. Find where the editor can
; go for the load: to where it waits
; during the run, or up against the
; clipboard, clear of what must be there
; when the program starts.
  call pHeld
  jp z,goKept
  ld hl,(Clip)
  ld de,KeepTop
  or a
  sbc hl,de
  ld hl,KeepAt
  jr nc,pStay
  ld hl,(Clip)
  ld de,SwapLen
  or a
  sbc hl,de
  ld de,RunIdle
  sbc hl,de
  add hl,de
  jr nc,pSaveAt
  ld h,0
  jr pSaveAt
pStay:
  ld (Base),de
pSaveAt:
  ld (SaveAt),hl
  jp goRun

; Save the program if A is not 0, showing
; its name. An untitled one asks for it.
pRunSave:
  or a
  ret z
  ld de,SaveMsg
  call pNote
  ld de,DocName
  call edMsg
  call docFile
  jp saveDoc

; DE where the cells start, BC where those
; of strings start and HL where they end.
pVars:
  ld hl,(ClipAt)
  push hl
  ld bc,(nNum)   ; numbers and strings
  ld a,b
  ld b,0
  add hl,bc
  add hl,bc
  add hl,bc
  add hl,bc
  push hl
  ld c,a
  add hl,bc
  add hl,bc
  add hl,bc
  pop bc
  pop de
  ret

; BC, the length of the clipboard while
; editing, with carry clear.
pClipLen:
  ld hl,(Clip)
  ld bc,(Base)
  or a
  sbc hl,bc
  ld b,h
  ld c,l
  ret

; Bring the clipboard back to Base.
pClipDn:
  ld hl,(MemTop)
  ld de,(Clip)
  or a
  sbc hl,de
  ld b,h
  ld c,l
  ld hl,(Base)
  push hl
  add hl,bc
  ld (Clip),hl
  pop hl
  ex de,hl
  jp pMove

; A link error moves to column 0 of
; the row. Run committed any draft.
pLinkErr:
  push af
  push hl
  call pUnshift
  pop hl
  ld (Cursor),hl
  xor a
  ld (Pos),a
  pop af
  ld de,Unfin
  dec a
  jr z,pLinkAt
  ld de,Dupl
  dec a
  jr z,pLinkAt
  ld de,NoLabel
pLinkAt:
  jp edError
pFault:
  ld hl,(Win)
pLocate:
  call lkheader
  ret z
  ld hl,(FaultNo)
  or a
  sbc hl,de
  ld hl,(after)
  jr nz,pLocate
  ld hl,(current)
  ld (Cursor),hl
  xor a
  ld (Pos),a
  ret

; Draw a shifted cursor row at offset 0
; before the cursor leaves it.
pUnshift:
  ld a,(HShift)
  or a
  ret z
pColumn0:
  xor a
  ld (Pos),a
  jp pRowOut

; A page of Height-2 rows keeps one row
; in common. Up moves the top as far as
; the first row, Down only while rows
; remain below the page.
pAnchor:
  ld hl,(Anchor)
  ld a,h
  or l
  ret nz
  ld hl,(Cursor)
  ld (Anchor),hl
  ret
pPaged:
  ld a,(KeyArg)
  cp 6
  jr z,pSelPage
  call pClear
  jr pPageAt
pSelPage:
  call pAnchor
pPageAt:
  ld a,(WantCol)
  ld (Pos),a
  ld hl,(Cursor)
  ld a,(Height)
  sub 2
  ld b,a
  ld c,a         ; kept by pSteps
  call pSteps
  ld (Cursor),hl
  ld b,c
  ld a,(NavKey)
  cp 'A'
  jr z,pTopBy
  ld hl,(PkTop)
  call pSteps    ; the bottom row
  ld a,b
  or a
  jr nz,pShown   ; the end is on it
  ld b,c
  call pSteps
  ld a,c
  sub b
  jr z,pShown
  ld b,a
pTopBy:
  ld hl,(PkTop)
  call pSteps
  ld (PkTop),hl
pShown:
  jp pPage

; Step HL by up to B rows in NavKey's
; direction. B is left as the steps not
; taken. C is kept.
pSteps:
  push bc
  ld a,(NavKey)
  cp 'A'
  jr z,pUp
  push hl
  call pNextRow
  pop de
  jr nz,pNext
  ex de,hl
  jr pStop
pUp:
  call pPrior
  jr z,pStop
pNext:
  pop bc
  djnz pSteps
  ret
pStop:
  pop bc
  ret

; Escape, an unknown key sequence or an
; Escape alone drops the preferred
; column and any selection.
pEscape:
  ld hl,WantCol
  ld (hl),255
  call pClear
  jp z,pWait
  jp pRedraw

; Clear any selection, with Z if there
; is none. If the page is current, only
; the selected rows on it are drawn
; again. The cursor row is the caller's.
pClear:
  ld hl,(Anchor)
  ld a,h
  or l
  ret z
  ld hl,0
  ld (Anchor),hl
  ld hl,Stale
  ld a,(Height)
  sub (hl)
  sbc a,a        ; FFh if current
  ld h,a
  ld l,2
  ld (Stale),hl
  or l
  ret

; Back from a prompt or a message. Put
; the title right and leave the page as
; it is. A fresh document, or a cursor
; off the page, needs the page.
edShow:
pBack:
  ld sp,EdStkTop
  call pHeadOn
  ld hl,Row
  jp pVRow
pHeadOn:
  ld a,(PkTop+1)
  inc a
  jp z,pShow
  call pHead
  call pTop
  ret z
  jp pPage

; The six commands after Return commit
; the current draft before acting.
Keys:     DB    8
          DW    pRub
          DB    13
          DW    pSplit
          DB    3
          DW    pYank
          DB    22
          DW    pPaste
          DB    24
          DW    pCut
          DB    1
          DW    pAll
          DB    6
          DW    pFind
          DB    18
          DW    pReplace
          DB    15
          DW    edOpen
          DB    17
          DW    edQuit
          DB    19
          DW    edSave
KeyTotal  EQU   11

pAll:
  ld hl,(TextEnd)
  call pPrior
  ld (Anchor),hl
  ld hl,(Win)
  ld (Cursor),hl
  xor a
  ld (Pos),a
  jp pPage

; Nonzero while TN_ROW draws the rows.
; The first page row out of date, and
; nonzero to draw only selected rows.
; The two are set as one word.
; The first column to draw through
; function 6, 0 again once used.
NoLabel:  DB    "Missing label$"
Normal:   DB    27,"[0m$"
Reverse:  DB    27,"[7m$"
Below:    DB    27,"[J$"
Region:   DB    27,"[r$"
Star:     DB    27,"[H*$"
; Messages go to the title row.
PkHead:   DB    27,"[0m",27,"[H"
Erase:    DB    27,"[K$"
