
; Match a keyword at HL, its first letter
; folded in A. KwMode 0 requires whole
; words (BZ-83/85/86); nonzero keeps the
; classic scan for explicit /C import.
kWord:
  push hl        ; to restore on a miss
  ld c,a         ; folded first letter
  call pkClsQ
  jr nz,kwLeadOk ; classic mode
  ld a,(PkPrev)
  or a
  jr z,kwLeadOk  ; first word of row
  dec hl
  ld a,(hl)
  inc hl
  call isIdent   ; preceded by ident?
  jr nc,kwLeadOk
  ld a,(PkPrev)
  cp $D3         ; OR after ERR?
  jr nz,kwNone
  ld a,c
  cp 'O'
  jr nz,kwNone
kwLeadOk:
  ld a,c
  sub 'A'        ; folded by caller
  inc hl
  ld c,a
  ld a,(hl)
  cp 'A'
  jr c,kwNone
  ld a,c
  call kwList
  ex de,hl
  pop hl         ; the source again
  push hl
  inc hl         ; past the letter

kwNext:
  ld a,(de)
  or a           ; the list's end?
  jr z,kwNone
  ld b,a         ; this entry's token
  inc de         ; its spelling
  push hl        ; this try's start

kwChar:
  ld a,(hl)
  call upper     ; the source's byte,
  ld c,a         ; folded
  ld a,(de)
  and $7F        ; less the end mark
  cp c           ; the same?
  jr nz,kwFail
  inc hl
  ld a,(de)
  inc de
  rla            ; the last byte?
  jr nc,kwChar
  ld c,a         ; last char << 1
  call pkClsQ
  jr z,kwWhole
  ld a,b
  cp $E3
  jr c,kwHit     ; classic mode
kwWhole:
  ld a,c
  srl a          ; last char & 7Fh
  cp 'A'         ; $, #, ( end a word
  jr c,kwHit
  ld a,(hl)
  call isIdent   ; C if [A-Za-z0-9_]
  jr nc,kwHit
  call kwComp    ; ERROR / DEFINT..STR?
  jr c,kwNoBnd
kwHit:
  pop af         ; drop this try's start
  pop af         ; and the original
  ld a,b         ; the token
  or a           ; matched: carry clear
  ret

kwNoBnd:
  pop hl         ; DE already at next entry
  jr kwNext

kwFail:
  pop hl         ; try the same source

kwSkip:
  ld a,(de)      ; skip the rest of
  inc de         ; this spelling
  rla            ; its last byte?
  jr nc,kwSkip
  jr kwNext      ; the next entry

kwNone:
  pop hl         ; nothing consumed
  scf
  ret

; Check compound keywords ERROR (ERR+OR)
; and DEFINT/DEFSNG/DEFSTR. Return NC if
; matched, C otherwise. Preserves B,DE,HL.
kwComp:
  ld a,b
kwErr:
  cp $D3         ; ERROR = ERR + OR?
  jr nz,kwDefQ
  push hl
  call isOr
  jr nz,kwErrNo
  inc hl
  inc hl
  ld a,(hl)
  call isIdent
  pop hl
  ret            ; C if ident after OR
kwErrNo:
  pop hl
  scf
  ret
isOr:
  ld a,(hl)
  call upper
  cp 'O'
  ret nz
  inc hl
  ld a,(hl)
  dec hl
  call upper
  cp 'R'
  ret
kwDefQ:
  cp $96         ; DEFINT/DEFSNG/DEFSTR?
  jr nz,kwCmpNo
  push bc
  push hl
  push de
  call tdMatch
  pop de
  pop hl
  pop bc
  ret
kwCmpNo:
  scf
  ret

; Return C if A is a letter, digit or '_'.
; Only AF changes.
isIdent:
  cp '_'
  jr z,idYes
  cp '0'
  jr c,idNo
  cp '9'+1
  ret c
  and $DF
  cp 'A'
  jr c,idNo
  cp 'Z'+1
  ret c
idNo:
  or a
  ret
idYes:
  scf
  ret

pkClsQ:
  ld a,(KwMode)
  or a
  ret

; A = initial minus A. HL returns its
; spelling list for scan and display.
kwList:
  ld e,a
  ld d,0
  ld hl,KEYWORDS
  add hl,de
  ld e,(hl)
  cp 13
  ld hl,KWNOLIST
  jr c,kwBase
  ld hl,KWL_N-1
kwBase:
  add hl,de
  ret
