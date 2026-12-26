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
pPaged:
  call pClear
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

; Control keys and their commands. The
; eight from Ctrl-R to Ctrl-T commit a
; changed row first.
Keys:     DB    8
          DW    pRub
          DB    13
          DW    pSplit
          DB    18
          DW    pRun
          DB    3
          DW    pYank
          DB    22
          DW    pPaste
          DB    24
          DW    pCut
          DB    25
          DW    pKill
          DB    2
          DW    bcLaunch
          DB    6
          DW    pFind
          DB    20
          DW    pReplace
          DB    15
          DW    edOpen
          DB    17
          DW    edQuit
          DB    19
          DW    edSave
          DB    11
          DW    edSavAs
KeyTotal EQU   14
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