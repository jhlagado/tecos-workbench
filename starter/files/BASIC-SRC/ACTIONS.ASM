; Whole-row inclusive selection.
pRange:
  ld de,(Cursor)

; As if the cursor were on row DE.
pSpan:
  push hl
  push bc
  ld hl,(Anchor)
  ld a,h
  or l
  jr nz,pOrder
  ld h,d
  ld l,e
pOrder:
  or a
  sbc hl,de
  add hl,de
  jr nc,pBounds
  ex de,hl
pBounds:
  ld (Low),de
  call rowAfter
  ld (High),hl
  pop bc
  pop hl
  ret
; A=80h if the row at HL is selected,
; otherwise 0.
pMark:
  ld de,(Anchor)
  ld a,d
  or e
  ret z
  call pInSel
  sbc a,a
  and $80
  ret

; Carry if HL is in [Low,High). HL kept.
pInSel:
  ld de,(Low)
  or a
  sbc hl,de
  add hl,de
  ccf
  ret nc
  ld de,(High)
  or a
  sbc hl,de
  add hl,de
  ret

; Cut deletes only after publication.
pYank:
  call pCopyAll
  jp pPlace
pCut:
  call pCopyAll
  jr pDelete
pKill:
  call pRange
pDelete:
  call pStage
  ld hl,(Low)
  ld de,(Win)
  or a
  sbc hl,de
  jr nz,pRemove
  ld hl,(High)
  call pAtEnd
  jr nz,pRemove
  ld a,13
  ld (PkLine),a
  call pAppend
pRemove:
  xor a
  ld (Pos),a
  ld hl,(High)
  call pAtEnd
  jr nz,pDrop
  ld hl,(Low)
  call pPrior
  push hl
  ld hl,(Stage)
  ld de,(NewTail)
  or a
  sbc hl,de
  pop hl
  jr nz,pDrop
  ld (LowBack),hl
  call pSwapTo
  jr pRemade
pDrop:
  call pSwap
pRemade:
  call pStar
  jp pPage

CbFcb     EQU   FileFCB
CbDma     EQU   Record
CbHad:    DB    0
CbPos:    DB    0
CbCr:     DB    0
%include "CLIPIO.ASM"

; The FCB and record are idle between
; Open and Save. DocName survives them.
pCopyAll:
  ld a,(DocName+1)
  cp 'n'         ; Untitled
  jr z,pNewClip
  call docFcb
  call pOwn
pNewClip:
  call pRange
  call cbStart
  jp c,pClipErr
  ld hl,(Low)
pCopyRow:
  call pExpand
  push hl
  ld hl,PkLine
pCopyChr:
  ld a,(hl)
  inc hl
  cp 13
  jr z,pCopyEnd
  call cbPut
  jr nc,pCopyChr
  jr pAbort
pCopyEnd:
  call cbEnd
  pop hl
  jr c,pAbort
  ld de,(High)
  or a
  sbc hl,de
  add hl,de
  jr nz,pCopyRow
  call cbFinish
  ret nc
  jr pClipErr
pAbort:
  call cbAbort
pClipErr:
  ld de,ClipMsg
  jp edError
ClipMsg:  DB    "Clipboard error$"

; Protect the shared text and both
; recovery names on SYSTEM.
pOwn:
  ld a,(FileFCB)
  or a
  jr nz,pOwnDrv
  ld a,(Home)
  inc a
pOwnDrv:
  ld hl,CbSys
  cp (hl)
  ret nz
  ld de,CbName
  ld c,3
pOwnName:
  ld hl,FileFCB+1
  ld b,11
pOwnByte:
  ld a,(de)
  inc de
  xor (hl)
  inc hl
  and $7F
  jr nz,pOwnSkip
  djnz pOwnByte
  jr pClipErr
pOwnRest:
  inc de
pOwnSkip:
  djnz pOwnRest
  dec c
  jr nz,pOwnName
  ret

; Stage native token rows. A retry
; after a sweep reopens at record 0.
; Ctrl-P pastes using classic mode.
pCPaste:
  ld a,2
  jr pPasteG
pPaste:
  xor a
pPasteG:
  ld (KwMode),a
  call pRange
  ld hl,(Anchor)
  ld a,h
  or l
  jr nz,pRepRows
  ld hl,(Low)
  ld (High),hl
pRepRows:
  call pStage
  call cbOpen
  jr c,pClipErr
pPasteR:
  ld hl,PkLine
pPasteCh:
  push hl
  call cbGet
  pop hl
  jr c,pPasteE
  cp 10
  jr z,pPasteLn
  ld (hl),a
  ld de,PkLine+255
  or a
  sbc hl,de
  jp nc,pLong
  add hl,de
  inc hl
  jr pPasteCh
pPasteLn:
  ld (hl),13
  call pAppend
  jr pPasteR
pPasteE:
  or a
  jp nz,pClipErr
  ld (hl),13
  ld de,PkLine
  sbc hl,de
  call nz,pAppend
  ld hl,(NewTail)
  ld de,(Stage)
  or a
  sbc hl,de
  call pClsOff
  jp nz,pDrop
  call pRevert
  jp pPlace

; Search through the active suffix,
; later rows and the wrapped prefix.
pFind:
  xor a
  jr pAsk
pReplace:
  ld a,1
pAsk:
  ld (Replace),a
  call pClear
  ld de,FindMsg
  call pNote
  ld a,b         ; the room left
  call getLine
  ld a,(INBUF+1)
  or a
  jp z,pBack
  ld (FindLen),a
  ld c,a
  ld b,0
  ld hl,INBUF+2
  ld de,Needle
  ldir
  ld a,(Replace)
  or a
  jr z,pSearch
  ld de,WithMsg
  call pNote
  ld a,b
  call getLine
pSearch:
  ld hl,(Cursor)
  ld (First),hl
  ld a,(Pos)
  ld (FromCol),a
  ld (Origin),a
  xor a
  ld (Wrapped),a
pTryRow:
  ld (HitRow),hl
  call pExpand
  ld hl,PkLine
  ld a,(FromCol)
  ld c,a
  ld b,0
  add hl,bc
  ex de,hl
  or a
  sbc hl,de
  inc hl         ; the CR ends it
  ld b,h
  ld c,l
  ex de,hl

; Look for the first character, then
; compare the rest after it.
pTry:
  ld a,(Needle)
  cpir
  jr nz,pLater
  push hl
  push bc
  ld de,Needle+1
  ld a,(FindLen)
  ld b,a
  jr pTestN
pTest:
  ld a,(de)
  cp (hl)
  jr nz,pMiss
  inc hl
  inc de
pTestN:
  djnz pTest
  pop bc
  pop hl
  dec hl
  jr pHit
pMiss:
  pop bc
  pop hl
  jr pTry
pLater:
  call pFinal
  jr z,pNone
  ld hl,(HitRow)
  call pNextRow
  jr nz,pCont
  ld a,1
  ld (Wrapped),a
  ld hl,(Win)
pCont:
  xor a
  ld (FromCol),a
  jr pTryRow

; Expand a row in long work, looking for
; a key before it.
pExpand:
  call pLook
  jp pkExpand

; The search is over, with a message
; only if it found nothing.
pNone:
  ld a,(Replace)
  cp 2
  jp z,pBack
  ld de,NoMatch
  jp edError

; Z on the last row to search, the first
; one again. Only the text before Origin
; is left to look at there.
pFinal:
  ld a,(Wrapped)
  dec a
  ret nz
  ld hl,(HitRow)
  ld de,(First)
  or a
  sbc hl,de
  ret

; Move to the match. Replace asks once
; the page is drawn, from pWait.
pHit:
  ld de,PkLine
  or a
  sbc hl,de
  ld a,l
  ld (HitAt),a
  call pFinal
  jr nz,pGoHit
  ld a,(HitAt)
  ld hl,Origin
  cp (hl)
  jr nc,pNone
pGoHit:
  call pUnshift
  ld a,(HitAt)
  ld hl,FindLen
  add a,(hl)
  ld (Pos),a
  ld hl,(HitRow)
  ld (Cursor),hl
  ld a,(Replace)
  ld (Asking),a
  jp pBack

; Enter changes the match, N skips it
; and both go on. Esc stops.
pChoose:
  xor a
  ld (Asking),a
  ld a,2
  ld (Replace),a
  ld de,ChgMsg
  call pNote
  call pWin
  call pPos
  call edAnswer
  jp nz,pOnward
  ld hl,(Cursor)
  call pkExpand
  ld hl,(HitAt)
  ld h,0
  ld de,PkLine
  ld a,(FindLen)
  add a,l
  ld l,a         ; H is 0
  add hl,de
  ld de,PkSrc
  call pCopyCh
  ex de,hl
  ld de,PkSrc+1
  or a
  sbc hl,de
  ld a,(HitAt)
  add a,l
  ld hl,INBUF+1
  add a,(hl)
  jp c,pLong
  ld a,(HitAt)
  ld e,a
  ld d,0
  ld hl,PkLine
  add hl,de
  ex de,hl
  ld a,(INBUF+1)
  or a
  jr z,pRest
  ld c,a
  ld b,0
  ld hl,INBUF+2
  ldir
pRest:
  ld hl,PkSrc
  call pCopyCh
  call pOne
  call pAppend
  call pSwap
  ld hl,INBUF+1
  ld a,(HitAt)
  add a,(hl)
  ld (Pos),a
  ld de,(Cursor)
  ld (HitRow),de
  call pFinal
  jr nz,pSwapped

; Origin moves with the text after it.
; It may lie inside the match.
  ld a,(Origin)
  ld hl,FindLen
  sub (hl)
  jr nc,pMovedBy
  xor a
pMovedBy:
  ld hl,INBUF+1
  add a,(hl)
  ld (Origin),a
pSwapped:
  call pRowOut
pOnward:
  ld a,(Pos)
  ld (FromCol),a
  ld hl,(Cursor)
  jp pTryRow

; Nothing else uses the idle draft while
; a search is under way.
Needle    EQU   Draft
FindMsg:  DB    "Find: $"
WithMsg:  DB    "With: $"
NoMatch:  DB    "No match$"
ChgMsg:   DB    "Change? Enter/N/Esc$"
