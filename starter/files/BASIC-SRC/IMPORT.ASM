; Accumulate warnings for one scan. Only
; staged classic input prompts. A failed
; scan retains the original source row.
impFlush:
  ld a,(Classic)
  or a
  ret z
  jp pFlush

spLog:
  push hl
  ld hl,ImpWarn
  set 0,(hl)
  pop hl
  ret

; D is the matched or newly allocated
; slot. Ignore that entry itself.
impPair:
  ld a,c
  cp 8
  ret c
  ld a,(NSlots)
  ld b,a
  ld hl,(Win)
impScan:
  dec hl         ; meta
  ld a,(hl)
  push af
  push bc
  call pkLen
  dec hl         ; slot
  ld e,(hl)
  sbc hl,bc      ; first letter
  pop bc
  pop af
  cp 8
  jr c,impNext
  xor c
  and $87        ; exclude labels
  jr nz,impNext
  ld a,e
  cp d
  jr z,impNext
  push de
  push bc
  push hl
  ld de,(PkName)
  ld b,2
impCmp:
  ld a,(de)
  call upper
  ld c,a
  ld a,(hl)
  call upper
  cp c
  jr nz,impEnd
  inc hl
  inc de
  djnz impCmp
impEnd:
  pop hl
  pop bc
  pop de
  jr nz,impNext
  ld hl,ImpWarn
  set 1,(hl)
  ret
impNext:
  djnz impScan
  ret

; Bits 0..2 record spelling, alias and
; unsupported keywords. Report raw text
; once, ignoring empty editor rows.
impCheck:
  ld a,(KwMode)
  or a
  ret z
  ld hl,(PkBody)
  inc hl
  ld a,(hl)
  inc a
  jr nz,impGood
  ld hl,PkLine
  call tdSpace
  cp 13
  ret z
  jr impSyn
impGood:
  ld a,(PkNest)
  or a
  jr nz,impSyn
  ld a,(ImpWarn)
  rra
  push af
  ld de,ImpSp
  call c,impTell
  pop af
  rra
  push af
  ld de,ImpAl
  call c,impTell
  pop af
  rra
  ret nc
impSyn:
  ld de,ImpBad

; Show the original numbered source.
; Esc calls pCancel before pSwap or
; the final move of a loaded file.
impTell:
  call pNote
  ld hl,PkLine
impText:
  ld a,(hl)
  cp 13
  jr z,impAsk
  call pOut
  inc hl
  djnz impText
impAsk:
  call edAnswer
  jp pHead

ImpBad:   DB    "Syntax? $"
ImpAl:    DB    "Alias? $"
ImpSp:    DB    "Spelling? $"
ImpWarn:  DB    0

; RUN, LOAD, SAVE, VERIFY, CONT, LIST,
; CLR, CMD, SYS, NEW and USR.
ImpUns:   DB    $8A,$93,$94,$95,$9A
          DB    $9B,$9C,$9D,$9E,$A2,$B7
