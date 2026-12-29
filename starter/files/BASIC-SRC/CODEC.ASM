; Scratch is live only in the editor.
; The scanner owns one bounded row.
; Input at PkLine ends in CR. Output
; at PkStart includes spelling edits.

pkInit:
  ld hl,LoadTop+2 ; leave Win intact
  ld b,StLen-2
  call edZero
  ld hl,(Win)
  ld (MemTop),hl
  ld hl,(Clip)
  ld (LResv),hl
  ret

pkScan:
  ld hl,(Clip)
pkStage:
  inc hl
  inc hl
  inc hl
  ld (PkBody),hl
  xor a
  ld (PkPass),a  ; count THEN before a colon
  ld (PkIndexV),a
  ld (PkLimit),a
  ld (PkSP),sp
  ld hl,LoadTop
  ld de,PkSave
  call pState
  ld hl,PkLine
  ld de,PkSrc
  ld bc,256
  ld a,13

; LDI keeps the zero flag.
pkInput:
  cp (hl)
  ldi
  jr nz,pkInput
  ld (PkEndIn),de
  ; Even the raw form must fit.
  ld hl,PkSrc
  ex de,hl
  or a
  sbc hl,de
  ld de,(PkBody)
  add hl,de
  inc hl
  call pkBound
  ld hl,PkPrev
  ld b,4         ; through PkBack
  call edZero
  ld (CallNm),a
  ld hl,PkSrc
  call bzLine
  ld hl,(PkBody)
  call pkPrint
  call pkDiff
  jr pkSize

; Reject a failed scan atomically.
; Raw rows retain the entire draft.

pkUndo:
  ld hl,PkSave
  ld de,LoadTop
  jp pState
pkFull:
  ld sp,(PkSP)
  call pkUndo
  scf
  ret
pkLongN:
  ld a,$FE       ; raw row: name > 16
  jr pkRawC0
pkRaw:
  ld a,$FF
pkRawC0:
  ld sp,(PkSP)
  push af
  call pkUndo
  pop af
  ld hl,PkLine
  ld de,(PkBody)
  ld (de),a
  inc de
  ld a,$FF
  ld (de),a
  inc de
pkRawC:
  ld a,(hl)
  cp 13
  jr z,pkSize
  ldi
  jr pkRawC

; Length counts from the last header
; byte, as in rowAfter and lkheader.
pkSize:
  ld (PkTail),de
  ex de,hl
  ld de,(PkBody)
  dec de
  or a
  sbc hl,de
  ex de,hl
  ld a,d
  or a
  jr z,pkShort
  ld (hl),e
  dec hl
  ld (hl),d
  dec hl
  ld e,0
pkShort:
  ld (hl),e
  ld (PkStart),hl
  ld hl,(PkSave+34)
  ld (LResv),hl
  or a
  ret

; Observe only completed emissions.
; A comma extends a list of targets.
; Before an emission reserve up to
; the remaining text plus six bytes
; for a decimal token, or 19 for DEF.
; New keys check this same frontier.
; It is under 517 bytes past DE, so with
; three pages clear DE will do for it.
pObserve:
  push hl
  ld (LResv),de
  ld a,(MemTop+1)
  sub d
  jr c,pkTight
  cp 3
  jr nc,pkRoomy

pkTight:
  push de
  ex de,hl
  ld hl,(PkEndIn)
  or a
  sbc hl,de
  ld de,5
  add hl,de
  ld a,h
  or a
  jr nz,pkWide
  ld a,l
  cp 19
  jr nc,pkWide
  ld l,19

pkWide:
  pop de
  add hl,de
  ld (LResv),hl
  call pkBound

pkRoomy:
  ld hl,(PkAt)
  or a
  sbc hl,de
  jr z,pkObsEnd
  add hl,de
  ld (PkAt),de
  ld b,(hl)
  ld hl,PkPrev
  ld c,(hl)
  call pkCheck
  ld (hl),b
  inc hl         ; PkDest
  ld (hl),0
  inc hl         ; PkNest
  inc hl         ; PkBack
  ld (hl),c
  dec hl
  ld a,b
  cp '('
  jr c,pkObsEnd  ; a name or literal
  jr nz,pkRight
  inc (hl)
pkRight:
  cp ')'
  jr nz,pkTest
  ld a,(hl)
  dec (hl)
  or a           ; unmatched close
  jr nz,pkObsEnd
  ld hl,ImpWarn
  set 2,(hl)
  jr pkObsEnd

pkTest:
  dec hl
  cp ','
  jr z,pkComma
  cp $89
  jr z,pkNeed
  cp $8D
  jr z,pkNeed
  cp $D5
  jr z,pkNeed
  cp $A7
  jr nz,pkElse
  push hl
  ld hl,PkPass
  inc (hl)
  pop hl
  jr pkTarget
pkElse:
  cp $CC
  jr z,pkTarget
  cp $A4
  jr nz,pkObsEnd
  ld a,c
  cp $CB
  jr nz,pkObsEnd
pkNeed:
  inc (hl)       ; 2 requires a target
  jr pkTarget

pkComma:
  ld a,c
  call isRef
  jr nz,pkObsEnd

pkTarget:
  inc (hl)

pkObsEnd:
  pop hl
  ret

; Keep the unsigned label and reserve
; two disposable bytes for each link.
pkInt:
  push hl
  ld hl,(CvOut)
  ld a,(PkDest)
  or a
  jr z,pkValue
  ld a,d
  cp $FA
  jp nc,pkRaw
pkNamed:
  ld a,(PkPrev)
  cp $8D
  jr z,pkSub
  cp $89
  ld a,13
  jr nz,pkRef
  ld a,(PkBack)
  cp $B0
  jr nz,pkJump
  ld a,d
  or e
  jr z,pkValue
pkJump:
  ld a,16
  jr pkFuse
pkSub:
  ld a,17
pkFuse:
  dec hl
  ld (PkAt),hl
pkRef:
  ld (hl),a
  inc hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  xor a
  ld (hl),a
  inc hl
  ld (hl),a
  jr pkNext
pkValue:
  ld a,d
  or a
  jr nz,pkWord
  ld (hl),11
  inc hl
  ld (hl),e
  jr pkNext
pkWord:
  ld (hl),8
  inc hl
  ld (hl),e
  inc hl
  ld (hl),d
pkNext:
  inc hl
  ex de,hl
  pop hl
  jp tkLoop

; Do not allow the interpreter to take
; a branch without its two cache bytes.
pkLast:
  ld b,0
pkCheck:
  ld a,b
  cp $CC         ; label, colon, ELSE
  jr nz,pkDestQ
  ld a,(PkBack)
  cp 18
  jp z,pkRaw
pkDestQ:
  ld a,(PkDest)
  cp 2
  ret nz
pkMust:
  ld a,b
  call isRef
  ret z
  ld a,b
  cp 11
  jp nz,pkRaw
  ld a,(PkBack)
  cp $B0
  ret z
  jp pkRaw

; Z for a plain or fused branch operand.
isRef:
  cp 13
  ret z
  and $FE
  cp 16
  ret

; Decode meta A to the name length in
; BC with carry clear.
pkLen:
  rrca
  rrca
  rrca
  and 15
  inc a          ; len (1..16)
  ld c,a
  ld b,0
  ret

; Labels have their own map page.
; Mark live slots and compact the names
; in allocation order before remapping.
clrMap:
  ld hl,PkCanon
  ld de,PkCanon+1
  ld bc,511
  ld (hl),0
  ldir
  ret
pkSweep:
  call clrMap
  ld (PkPass),bc    ; and Unswept
  call pkWalk
  ld bc,(MemTop)
  ld a,(PkTypes)
  push af
  push bc
  call pkInit
  pop bc
  pop af
  ld (PkTypes),a
  ld hl,(Win)
  ld d,h
  ld e,l
  jr swTest
pkEntryK:
  push bc        ; old dictionary bottom
  dec hl         ; meta
  ld a,(hl)
  dec hl         ; old slot
  ld c,(hl)
  push de        ; save dst
  push hl        ; save src-2
  push af        ; save meta
  and $87
  inc a
  call pkMap
  ld a,(hl)
  or a
  jr z,pkDead
  pop af         ; meta
  push af
  push hl
  call newSlot
  pop hl
  ld (hl),a
  ld c,a         ; C = new slot
  pop af         ; A = meta
  pop hl         ; HL = src-2
  pop de         ; DE = dst
  dec de
  ld (de),a      ; dst-1 = meta
  dec de
  ex de,hl
  ld (hl),c      ; dst-2 = new slot
  ex de,hl
  call pkLen
  dec hl         ; src-3 (last char)
  dec de         ; dst-3
  lddr           ; overlap-safe copy
  inc hl         ; next src
  inc de         ; next dst
  jr pkSwNext
pkDead:
  pop af         ; meta
  pop hl         ; src-2
  pop de         ; dst unchanged
  call pkLen
  sbc hl,bc      ; next src
pkSwNext:
  pop bc
swTest:
  or a
  sbc hl,bc
  add hl,bc
  jr nz,pkEntryK
  ld (MemTop),de
  ld a,1
  ld (PkPass),a
pkWalk:
  ld hl,(Win)
pkRow:
  call lkheader
  ret z
  inc d
  jr z,pkAfter
pkToken:
  ld a,(hl)
  or a
  jr z,pkAfter
  cp 8
  jr c,pkLive
  cp 18
  jr z,pkDefS
  call isRef
  jr nz,pkStep
pkRefS:
  inc hl
  inc hl
  ld a,(hl)
  dec hl
  dec hl
  cp $FA
  jr nz,pkStep
  ; FA and 18 use the label page.
pkLive:
  push hl
  jr pkUse
pkDefS:
  push hl
  inc hl
pkUse:
  inc hl
  ld c,(hl)
  push hl
  call pkMap
  ld a,(PkPass)
  or a
  jr nz,pkMove
  ld (hl),1
pkMove:
  ld a,(hl)
  pop hl
  jr z,pkMarked
  ld (hl),a
pkMarked:
  pop hl
pkStep:
  call tokSkip
  jr pkToken
pkAfter:
  ld hl,(after)
  jr pkRow
; Numeric slots grow from zero, scalar
; strings down from 255. Together they
; use at most 255 bytes. Label tokens
; (18, FA) and label meta+1 (81h) use
; the second page.
pkMap:
  ld hl,PkCanon
  cp 3
  jr nz,mapKind
  ld a,c
  cpl
  ld c,a
  jr pkIndex
mapKind:
  cp 18
  jr c,pkIndex
  inc h
pkIndex:
  ld b,0
  add hl,bc
  ret

; HL is the exclusive end. Do not
; let an unfinished row touch a key.
pkBound:
  call pkCeil
  ret c
  ret z
  jp pkFull
pkCeil:
  push de
  ld de,(MemTop)
  or a
  sbc hl,de
  pop de
  ret
