; Crunching a line's keywords into the
; reference's token bytes, in place, as
; its interpreter does when a line is
; entered. The statement compilers then
; read tokens, not spellings. The
; source reader has already refused any
; byte that is not ASCII, so every byte
; from 80h up is a token. A string
; literal, the rest of a line after REM
; and DATA's items keep their bytes.

; Crunch the zero-ended line body at HL,
; at most 255 bytes. Each keyword
; becomes its token and ? becomes
; PRINT's. The result is never longer,
; so it is written over the source
; behind the reading cursor. Elsewhere
; than in quotes, REM and DATA, letters
; fold to upper case. Spaces and tabs
; stay for the statement compilers.
; Returns HL at the start. AF, BC and
; DE change, and KToken.

crunch:
  push hl        ; the start, returned
  ld d,h         ; DE writes, HL reads
  ld e,l
  ld c,0         ; bit 0: DATA, bit 1: digit

lxMain:
  ld a,(hl)
  or a           ; the line's end
  jp z,lxEnd
  cp 34          ; a quote, even in DATA
  jp z,lxQuote
  bit 0,c        ; in DATA's items?
  jp nz,lxData
  cp 32          ; a space stays
  jr z,lxClrC
  cp 9           ; and so does a tab
  jr z,lxClrC
  cp '?'         ; short for PRINT
  jp z,lxQuery
  cp '&'         ; a hex constant?
  jp z,lxHex
  call upper
  cp '0'         ; below the digits?
  jr nc,lxHigh

; Of the bytes below the digits only
; the operators * + - and / are
; keywords. A decimal point joins a
; numeric literal (blocking a keyword
; on its right); other punctuation
; clears the left-boundary flag.

  cp 39          ; apostrophe ends code
  jp z,lxEnd
  cp '*'         ; below the four?
  jr c,lxClrC
  cp ','         ; between them
  jr z,lxClrC
  cp '.'         ; decimal point
  jr z,lxDig
  jr lxLook

; Digits set bit 1 of C (left boundary
; for keywords); colon and semicolon
; clear it. A letter after a digit must
; begin an exponent (E[+-]?digit), and a
; leading _ fails.

lxHigh:
  cp '9'+1       ; a digit?
  jr c,lxDig
  cp 60          ; : or ;
  jr c,lxClrC
  cp '_'         ; stray underscore?
  jp z,synErr
  bit 1,c        ; digit right before?
  jr z,lxLook
  cp 'A'         ; letter after digit?
  jr c,lxLook
  cp 'Z'+1
  jr nc,lxLook
  cp 'E'         ; exponent only
  jp nz,synErr
  call lxExpOk   ; E[+-]?digit?
  jp c,synErr
  ld a,'E'       ; copy exponent E
  jr lxClrC

lxDig:
  set 1,c        ; digit ends here
  jr lxCopy

lxClrC:
  res 1,c        ; non-word byte
  jr lxCopy

lxLook:
  res 1,c        ; keyword or operator
  push bc        ; the flags
  push de        ; the writing cursor
  call kWord
  pop de
  pop bc
  jr c,lxOther   ; not a keyword

; DATA keeps its items' bytes up to the
; next colon.

  cp $83         ; DATA?
  jr nz,lxNotDat
  ld c,1         ; its items follow

lxNotDat:
  cp $8F         ; REM: the rest stays
  jp z,lxRem
  jp fbCrunch

lxOther:
  ld a,(hl)      ; kWord lost the byte
  call upper     ; part of a name
  ld (de),a
  inc hl
  inc de
  cp 'A'         ; started a word?
  jr c,lxBack
  cp 'Z'+1
  jr nc,lxBack

lxWord:
  ld a,(hl)
  call upper
  call isIdent   ; letter, digit or _
  jr nc,lxBack
  ld (de),a
  inc hl
  inc de
  jr lxWord

lxCopy:
  inc hl         ; one byte as it is

lxPut:
  ld (de),a
  inc de

lxBack:
  jp lxMain

lxQuery:
  res 1,c        ; PRINT is a keyword
  inc hl         ; past the ?
  ld a,$99       ; the PRINT token
  jr lxPut

lxData:
  cp ':'         ; DATA ends at a colon
  jr nz,lxCopy
  ld c,0         ; keywords again
  jr lxCopy

; &H and up to four hex digits become
; the same number in decimal, as a
; signed word: &HFFFF is -1, as in
; Microsoft BASIC, so the bit operators
; take it. The digits are never longer
; than the constant, so they are
; written over it. A negative value is
; marked with D0h, which no keyword
; gives, and not the minus token: the
; constant stays one value, so &HFFFF^2
; is (-1)^2. An & without H is copied.

lxHex:
  inc hl
  ld a,(hl)
  call upper
  cp 'H'         ; the H of &H?
  jr z,lxhVal
  dec hl         ; no: the & alone
  ld a,'&'
  jr lxClrC

lxhVal:
  inc hl         ; the first digit
  push bc        ; the DATA flag
  push de        ; the writing cursor
  ld de,0        ; the value so far

lxhDig:
  ld a,(hl)
  call upper
  sub '0'        ; below the digits?
  jr c,lxhDone
  cp 10          ; 0 to 9?
  jr c,lxhAdd
  sub 7          ; A follows 9
  cp 10          ; between 9 and A?
  jr c,lxhDone
  cp 16          ; past F?
  jr nc,lxhDone

lxhAdd:
  ex de,hl       ; HL = the value
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,hl      ; up four bits
  or l
  ld l,a         ; and the digit in
  ex de,hl
  inc hl         ; past the digit
  jr lxhDig

lxhDone:
  ex (sp),hl     ; HL writes from here
  bit 7,d        ; negative as a word?
  jr z,lxhPos
  ld (hl),$D0    ; the negative mark
  inc hl
  xor a
  sub e          ; DE = its size
  ld e,a
  sbc a,a
  sub d
  ld d,a

lxhPos:
  ex de,hl       ; HL = value, DE writes
  xor a
  ld (KToken),a  ; no digit written yet
  ld bc,$D8F0    ; -10000
  call lxhPlace  ; ten thousands
  ld bc,$FC18    ; -1000
  call lxhPlace  ; thousands
  ld bc,$FF9C    ; -100
  call lxhPlace  ; hundreds
  ld bc,$FFF6    ; -10
  call lxhPlace  ; tens
  ld a,l
  add a,'0'      ; units always
  ld (de),a
  inc de
  pop hl         ; the source
  pop bc         ; the flags
  set 1,c        ; hex ends on a digit
  jp lxMain

; Write one decimal digit of HL at DE,
; for the place whose negated value is
; BC, and leave the rest in HL. A zero
; before any other digit is skipped.
; KToken is nonzero once a digit is
; written. AF and C change.

lxhPlace:
  ld a,'0'-1     ; counts the place

lxhSub:
  inc a
  add hl,bc      ; one less of it
  jr c,lxhSub    ; until it goes under
  sbc hl,bc      ; put the last back
  cp '0'         ; a zero digit?
  jr nz,lxhPut
  ld c,a
  ld a,(KToken)
  or a           ; a leading zero?
  ld a,c
  ret z          ; skipped

lxhPut:
  ld (de),a      ; the digit
  inc de
  ld (KToken),a  ; digits have begun
  ret

; Copy a string literal and its quotes.
; One left open ends with the line.

lxQuote:
  res 1,c        ; quote breaks left word
  ld (de),a      ; the opening quote
  inc de
  inc hl

lxqLoop:
  ld a,(hl)
  or a           ; open to the end
  jr z,lxEnd
  ld (de),a
  inc de
  inc hl
  cp 34          ; the closing quote?
  jr nz,lxqLoop
  jp lxMain

lxRem:
  ld (de),a      ; the REM token
  inc de

lxRaw:
  ld a,(hl)
  or a           ; the line's end
  jr z,lxEnd
  ld (de),a      ; REM's text unchanged
  inc de
  inc hl
  jr lxRaw

lxEnd:
  xor a          ; the new end
  ld (de),a
  pop hl         ; the start
  ret

; KEYWORDS is 26 words, the address of
; the list of spellings for each first
; letter, and KWOTHER is the list for
; those that start with anything else.
; A list's entry is a token, then its
; spelling with bit 7 set on the last
; byte, and a zero ends the list. A
; letter's list leaves the letter out.
; Entries are in token order, so the
; first that matches is the one a
; single list would give.

; Match a keyword at HL, folding the
; source's case, as a whole word.
; On a match, return carry clear and the
; token in A and KToken, with HL past
; the spelling. Otherwise return carry
; set with HL unchanged. BC and DE
; change.

kWord:
  push hl        ; to restore on a miss
  ld a,(hl)
  call upper
  ld de,KWOTHER  ; not a letter
  sub 'A'
  cp 26          ; a letter?
  jr nc,kwNext
  add a,a        ; two bytes a list
  ld e,a
  ld d,0
  ld hl,KEYWORDS
  add hl,de
  ld e,(hl)      ; DE = its list
  inc hl
  ld d,(hl)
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
  srl a          ; last char & 7Fh
  cp 'A'         ; $, #, ( or operator?
  jr c,kwHit
  cp 'Z'+1       ; ^ ends a word too
  jr nc,kwHit
  ld a,(hl)
  call upper
  call isIdent   ; continues an ident?
  jr nc,kwHit
  call kwComp    ; ERROR / DEFINT..STR?
  jr c,kwNoBnd

kwHit:
  pop af         ; drop this try's start
  pop af         ; and the original
  ld a,b         ; the token
  ld (KToken),a
  or a           ; matched: carry clear
  ret

kwNoBnd:
  pop hl         ; DE already at next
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
; and DEFINT/DEFSNG/DEFSTR using the
; same token-and-tail table format as
; KEYWORDS. Return NC if matched, C
; otherwise. Preserves B, DE and HL.

kwComp:
  push de
  ld de,KwCmpT

kwCmpL:
  ld a,(de)
  or a           ; end of table?
  jr z,kwCmpN
  inc de
  cp b           ; this token?
  jr nz,kwCmpS
  push hl        ; try this tail

kwCmpC:
  ld a,(hl)
  call upper
  ld c,a
  ld a,(de)
  and $7F
  cp c           ; matches?
  jr nz,kwCmpM
  inc hl
  ld a,(de)
  inc de
  rla            ; last byte of tail?
  jr nc,kwCmpC
  ld a,(hl)
  call upper
  call isIdent   ; C if ident continues
  pop hl
  pop de
  ret            ; NC if whole compound

kwCmpM:
  pop hl

kwCmpS:
  ld a,(de)
  inc de
  rla            ; skip to next entry
  jr nc,kwCmpS
  jr kwCmpL

kwCmpN:
  pop de
  scf
  ret

KwCmpT:   DB    $D3,"O",$D2
          DB    $96,"IN",$D4
          DB    $96,"SN",$C7
          DB    $96,"ST",$D2
          DB    0

; Return NC when HL at E begins a valid
; numeric exponent (E[+-]?digit), else
; C. Preserves BC, DE and HL.

lxExpOk:
  push hl
  inc hl
  ld a,(hl)
  cp '+'
  jr z,lxeSgn
  cp '-'
  jr nz,lxeDig

lxeSgn:
  inc hl
  ld a,(hl)

lxeDig:
  pop hl
  cp '0'
  ret c
  cp '9'+1
  ccf
  ret
