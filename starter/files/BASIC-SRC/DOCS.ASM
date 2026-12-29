; Documents: Open, Save and the name.

edOpen:
  call edAsk
  ld de,OpenMsg
  call edName
  xor a
  ld (KwMode),a
  call edLoad
  xor a
  ld (Classic),a
  jp edShow
edSave:
  call impFlush
  call docFile
  jr docSave
edSavAs:
  call impFlush
  call docPrm
docSave:
  call saveDoc
  ld a,1
  ld (Noted),a
  jp edShow
saveDoc:
  call pOwn
  call ioWrite
  call pSave
edSaved:
  call ioCommit
  call pSaved
  call ioTarget
  ld hl,FileFCB
  jr docSet

edName:
  call pNote
  ld a,b         ; the room left
  cp 14
  jr c,edRoom
  ld a,14
edRoom:
  call getLine
  ld hl,INBUF+1
  ld b,(hl)
  inc hl
  ld a,b
  or a
  jp z,edShow
  jp ioName

; Fill the control block with the name of
; the document, or ask for one if it is
; untitled.
docFile:
  ld a,(DocName+1)
  cp 'n'         ; mixed-case Untitled
  jr z,docPrm

docFcb:
  ld hl,DocName
  push hl
  ld a,'$'
  ld bc,15
  cpir
  ld a,14
  sub c
  ld b,a
  pop hl
  jp ioName

docPrm:
  ld de,SaveMsg
  call edName
  call ioFind
  jr nz,docRep
  ld a,h         ; BDOS error class
  or a
  ret z
  jp ioError
docRep:
  call docInput
  call pNote
  ld de,RepFile
  call edPrompt
  call edAnswer
  ret z
  jp edShow

; Keep the document name separately
; from BASIC's reusable file slot.
; HL points to the successful FCB.

docInput:
  ld hl,FileFCB
  ld de,INBUF
  push de
  call docText
  pop de
  ret
docSet:
  ld de,DocName
  call docText
  xor a
  ld (Dirty),a
  ret
docText:
  ld a,(hl)
  or a
  jr z,docBase
  add a,'A'-1
  ld (de),a
  inc de
  ld a,':'
  ld (de),a
  inc de
docBase:
  inc hl
  ld b,8
  call docPart
  ld a,(hl)
  and $7F
  cp 32
  jr z,docEnd
  ld a,'.'
  ld (de),a
  inc de
  ld b,3
  call docPart
docEnd:
  ld a,'$'
  ld (de),a
  ret
docPart:
  ld a,(hl)
  inc hl
  and $7F
  cp 32
  jr z,docNext
  ld (de),a
  inc de
docNext:
  djnz docPart
  ret
OpenMsg:  DB    "Open: $"
RepFile:  DB    "Replace? Enter/Esc$"
SaveMsg:  DB    "File:$"
SavedMsg: DB    "Saved $"
NewMsg:   DB    "New $"
