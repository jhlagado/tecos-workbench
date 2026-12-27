; The size of an element of kind A, 0
; to 2, in C: 4 for an f32, 2 for an
; integer and 3 for a string. Only AF
; and C change.

elSize:
  ld c,4         ; an f32
  or a
  ret z
  ld c,2         ; an integer
  dec a
  ret z
  inc c          ; 3, a string
  ret

; The bracketed subscripts at HL into
; new slots, each floored to a word by
; AR_SUB. Return B their count, DE the
; first's payload and HL after ). Main
; registers change.

subS:
  call nested
  ld a,(hl)
  cp '('         ; the bracket
  jp nz,synErr
  ld b,0         ; none yet

subLoop:
  inc hl         ; past ( or ,
  push bc
  rst $08        ; DE = the subscript
  call topTag
  cp 2           ; a word?
  jr nz,subF32
  inc de
  ld a,(de)      ; its high byte
  dec de
  rla            ; not negative:
  jr nc,subWord  ; as it is

subF32:
  call numTop    ; a number
  push hl
  ex de,hl
  call AR_SUB    ; a word, in place
  pop hl

subWord:
  pop bc
  inc b          ; one more
  ld a,(hl)
  cp ','         ; another?
  jr z,subLoop
  call close     ; the ) after them
  push hl
  call topPay    ; DE = the last
  ex de,hl
  ld de,-5       ; back a slot
  ld a,b         ; the count

subBack:
  dec a          ; at the first?
  jr z,subDone
  add hl,de      ; back one
  jr subBack

subDone:
  ex de,hl       ; DE = the first
  pop hl
  ret

; A bracketed expression.

prbrack:
  inc hl         ; past (
  call nested
  rst $08        ; inside it

; Expect ) at HL and step past it.

close:
  ld a,')'
expect:
  cp (hl)
  inc hl         ; preserve comparison
  ret z
  jp synErr
openP:
  call nested
  ld a,'('
  jr expect

; As exprP, after a sign.
exprN:
  call nested
  jp exprP

; Rows can nest brackets and signs without
; using value slots, so each one checks the
; stack. OUT OF MEMORY leaves StkRoom bytes
; for the deepest use between two checks.
; A call of DEF FN has its bracket. Only
; DE and F change.

nested:
  ex de,hl
  ld hl,-ExFloor
  add hl,sp
  ex de,hl
  ret c
  jp outMem

comma:
  ld a,','
  jr expect

; Minus and its operand, which binds
; above every operator but ^, so -2^2
; is -4.

prMinus:
  inc hl         ; past -
  ld c,125       ; unary minus
  call exprN     ; DE = the operand
  call numWord   ; a number
  push hl
  ex de,hl       ; HL = it
  call WD_NEG    ; a word or an f32
  pop hl
  ret

prPlus:
  inc hl         ; past +
  ld c,125
  call exprN
  jr numWord     ; a number

; NOT and its operand, below the
; relations, so NOT A=B is NOT (A=B).

prNot:
  inc hl         ; past NOT
  ld c,90        ; NOT's priority
  call exprN     ; DE = the operand
  call numWord   ; a number
  push hl
  ex de,hl       ; HL = it
  call WD_NOT    ; a word or an f32
  pop hl
  ret

; D0h: a negative &H constant, one
; value.

prNegC:
  inc hl         ; past the mark
  call primary   ; its size
  call topPay    ; DE = it
  call numTop    ; an f32
  xor a          ; negate

; Apply unary operation A to slot DE.

prUna:
  push hl
  ex de,hl       ; HL = the slot
  call F32UNA
  pop hl
  ret

; SGN, INT and ABS, with their bracket.

prfunc:
  ld b,a         ; the function
  call fnArg     ; DE = a number
  ld a,b
  cp $B5         ; INT
  jr z,prFloor
  cp $B4         ; SGN is 2
  ld a,2
  jr z,prUna
  ld a,1         ; ABS is 1
  jr prUna

prFloor:
  push hl
  ex de,hl       ; HL = the slot
  call F32FLO    ; floored
  pop hl
  ret

; SQR, RND, LOG, EXP, COS, SIN, TAN and
; ATN: the argument in brackets, then
; the maths module's MF_FN, or RND's
; module, with A the function's number
; from 0, as BASEC's code calls them.

prMath:
  sub $BA        ; 0 to 7
  ld b,a
  call fnArg     ; DE = a number
  push hl
  ex de,hl       ; HL = the slot
  ld a,b
  cp 1
  jr z,prRnd
  call MF_FN
  pop hl
  ret
prRnd:
  call RN_FN     ; A is 1
  pop hl
  ret

; The bracketed number of a function:
; return DE at it, HL after ). B
; survives. Main registers change.

fnArg:
  inc hl         ; past the token
  ld a,(hl)
  cp '('         ; its bracket
  jp nz,synErr
  push bc
  call prbrack   ; DE = the argument
  pop bc

; The top slot must be a number, DE at
; it. A word is made an f32 in place.
; Only AF changes.

numTop:
  call topTag
  or a           ; an f32?
  ret z
  cp 2           ; a word?
  jp nz,typeErr

; Make the top slot an f32 if it is a
; word. Returns A zero. Only AF
; changes.

topF32:
  push de
  push hl
  call topPay    ; DE = its payload
  ex de,hl
  call WD_F32    ; made f32
  pop hl
  pop de
  xor a          ; A zero
  ret

; The top slot must be a number, an f32
; or a word, left as it is. Only AF
; changes.

numWord:
  call topTag
  or a           ; an f32?
  ret z
  cp 2           ; a word?
  ret z
  jp typeErr

; A = the top slot's tag, 0 or 1, a word
; made an f32 first. Only AF changes.

numTag:
  call topTag
  cp 2           ; a word?
  ret nz
  jr topF32

; The top slot must be a string. Only
; AF changes.

strTop:
  call topTag
  dec a          ; a string?
  ret z
  jp typeErr

; LEN, STR$, VAL, ASC, CHR$, LEFT$,
; RIGHT$ and MID$, C3h to CAh, as BASEC's
; code calls the string module.

prsFn:
  ld b,a         ; the function
  inc hl
  call openP
  push bc
  rst $08        ; DE = the first
  pop bc
  ld a,b
  cp $C8         ; LEFT$ to MID$
  jr nc,prSub
  call close     ; one argument
  ld a,b
  cp $C3         ; LEN
  jr z,prLen
  cp $C6         ; ASC
  jr z,prAsc
  cp $C4         ; STR$
  jr z,prStrS
  cp $C5         ; VAL
  jr z,prVal

; CHR$: a checked byte, then the string.

  call numWord   ; a number
  call chkByte   ; 0 to 255
  push hl
  ex de,hl       ; HL = the slot
  call ST_CHR
  pop hl
  jr tagStr      ; now a string

prLen:
  call strTop
  ld a,(de)
  jp putByte
prAsc:
  call strTop
  ld a,(de)
  or a
  jp z,QHOOK
  inc de
  ld a,(de)
  ld c,a
  inc de
  ld a,(de)
  ld b,a
  ld a,(bc)
  jp prByte

; STR$: the number as PRINT writes it,
; less the space after, made a string.

prStrS:
  call numTop
  push hl
  push de        ; the slot
  ex de,hl
  call F32FMT    ; HL text, B length
  pop de
  call ST_MAKE   ; into the slot
  pop hl
  jr tagStr

; VAL: the string's bytes parsed, with
; plain ASCII signs.

prVal:
  call strTop
  push hl
  ld a,(de)      ; the length
  ld b,a         ; its length
  inc de
  ld a,(de)
  ld l,a         ; its address
  inc de
  ld a,(de)
  ld h,a         ; its bytes
  dec de
  dec de         ; the slot again
  ld c,0         ; ASCII signs
  call F32DEC
  pop hl

; Tag the top slot a number, or with
; tagStr a string. Changes AF and DE.

tagNum:
  xor a          ; 0, a number
  jr tagSet

tagStr:
  ld a,1         ; 1, a string

tagSet:
  call topPay
  dec de
  ld (de),a
  ret

; LEFT$, RIGHT$ and MID$: the string,
; then one or two checked bytes, each
; in the next slot, then ST_SUB with A
; 0, 1, 2 or 3, as BASEC's code has it.

prSub:
  call strTop
  call comma
  push bc
  call argByte   ; DE = its value
  pop bc
  ld c,1         ; one count so far
  ld a,(hl)
  cp ','         ; a second?
  jr nz,prsOne
  ld a,b
  cp $CA         ; only MID$ has one
  jp nz,synErr
  inc hl
  push bc
  call argByte   ; DE = its value
  pop bc
  inc c          ; two counts

prsOne:
  call close
  push hl
  push bc
  ld a,b
  sub $C8        ; 0, 1 or 2
  cp 2           ; MID$?
  jr nz,prsOp
  ld a,c
  cp 2           ; with a length: 2
  ld a,2
  jr z,prsOp
  inc a          ; without: 3

prsOp:
  push af
  ld hl,(RT_CTX+8)
  ld de,-5       ; back a slot
  add hl,de
  dec c          ; one count?
  jr z,prsStr
  add hl,de      ; past two slots

prsStr:
  add hl,de      ; the string's slot
  inc hl         ; its payload
  ld d,h         ; DE = HL
  ld e,l
  inc de         ; the next payload
  inc de         ; five bytes on
  inc de
  inc de
  inc de
  pop af         ; the operation
  push hl
  call ST_SUB    ; the result there
  pop de         ; the string's
  pop bc
  dec c          ; two counts?
  call nz,dropSlot
  rst $20        ; the counts freed
  pop hl
  ret

; STRING$(count, character): the count a
; checked byte, the character one too
; or a string. ST_SUB's neighbour
; ST_STG makes it in the count's slot.

prStg:
  inc hl         ; past STRING$
  call openP
  call argByte   ; DE = its value
  call comma
  push de        ; the count's slot
  rst $08        ; DE = the character
  call numTag
  or a           ; a number?
  push af
  call z,chkByte
  call close
  pop af         ; its tag
  pop bc         ; the count's slot
  push hl
  ld h,b
  ld l,c         ; HL = the count
  call ST_STG    ; A 0 number, 1 text
  rst $20        ; the character
  pop hl
  jp tagStr

; INKEY$: the next key, or "".

prKey:
  inc hl         ; past INKEY$
  call newStr    ; DE = the slot
  push hl
  call ST_KEY
  pop hl
  ret

; Make the number in the slot at DE a
; checked byte: a word as it is, an f32
; by F32I16 in place, then ILLEGAL
; QUANTITY unless its high
; byte is 0, as BASEC's code does. DE
; and HL survive.

chkByte:
  dec de
  ld a,(de)      ; its tag
  inc de
  cp 2           ; a word already?
  jr z,chkWord
  push hl
  push de
  ld h,d
  ld l,e         ; in place
  call F32I16
  pop de
  pop hl

chkWord:
  inc de
  ld a,(de)      ; the high byte
  dec de
  or a           ; above 255?
  ret z
  jp QHOOK       ; ILLEGAL QUANTITY

; Take a new slot, a number's or with
; newStr a string's: DE = its payload,
; context word 8 past it. Too many is
; OUT OF MEMORY. Only AF and DE change.

newNum:
  xor a          ; tag 0
  jr newSlot

newStr:
  ld a,1         ; tag 1
  jr newSlot

newWord:
  ld a,2         ; tag 2, a word

; Take a new slot tagged A.

newSlot:
  push hl
  ld hl,(RT_CTX+8)
  ld de,VStkEnd
  ld d,a
  ld a,l
  cp e
  jp z,outMem
  ld (hl),d
  ld a,d
  ld (LastTag),a
  inc hl
  ld d,h
  ld e,l
  inc hl
  inc hl
  inc hl
  inc hl
  ld (RT_CTX+8),hl
  pop hl
  ret

; HL = the f32 or integer cell of slot
; A, or with strCell the string cell.
; Only AF and HL change.

varCell:
  push de
  ld l,a         ; the slot
  ld h,0
  add hl,hl      ; times four
  add hl,hl
  ld de,(VarBase)
  add hl,de      ; its cell
  pop de
  ret

strCell:
  push de
  ld l,a         ; the slot
  ld h,0
  ld d,h
  ld e,l
  add hl,hl      ; times three
  add hl,de
  ld de,(StrBase)
  add hl,de      ; its cell
  pop de
  ret

; Free the top slot. Only AF and DE
; change.

dropSlot:
  ld de,(RT_CTX+8)
  push hl
  ld hl,-5       ; back five bytes
  add hl,de
  ld (RT_CTX+8),hl
  pop hl
  ret

; The priorities of + - * / ^ AND and
; OR, AAh to B0h.

OpPri:    DB    119,119,123,123
          DB    127,80,70
