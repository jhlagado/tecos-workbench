; BAZ's expressions. A value is in an
; evaluation slot, five bytes as the
; runtime has them: a tag, 0 for a
; number and 1 for a string, then an
; f32 or a string's descriptor. The
; slots are the runtime's arena, from
; VStk up to context word 8, so the
; string collector sees them. Operators
; take BASEC's priorities, from the
; compiler's XPPTAB, and each operation
; is the runtime call BASEC's code makes,
; so a value comes out the same under
; both. A number's cell is four bytes
; for each slot from VarBase, a
; string's three from StrBase.

; Evaluate the expression at HL into a
; new slot. Return HL after it and DE at
; the slot's payload. Main registers
; change.

expr:
  ld a,2         ; words preferred
  ld (LastTag),a
  ld c,0         ; any priority

; As expr, taking operators of priority
; C or above only.

exprP:
  push bc        ; the least priority
  call primary   ; the first operand

exLoop:
  call opPeek    ; A priority, E op
  pop bc
  or a           ; no operator?
  jr z,exDone
  cp c           ; below the least?
  jr c,exDone
  push bc        ; only for another op
  push de        ; the operator
  ld c,a
  inc c          ; tighter on the right
  ld b,d
advance:
  inc hl
  djnz advance
  call exprP     ; the right operand
  pop de         ; the operator
  call apply     ; left op right
  jr exLoop

exDone:

; DE = the top slot's payload. Only DE
; changes.

topPay:
  ld de,(RT_CTX+8)
  dec de         ; back four bytes
  dec de
  dec de
  dec de
  ret

; A = the top slot's tag. Only AF
; changes.

topTag:
  push hl
  ld hl,(RT_CTX+8)
  ld a,l
  sub 5          ; back five bytes
  ld l,a
  jr nc,ttHave
  dec h

ttHave:
  ld a,(hl)      ; the tag
  pop hl
  ret

; Step HL forward A bytes. Only HL and
; A change.

opPeek:
  ld a,(hl)      ; the next byte
  ld e,a
  ld d,1         ; one byte
  cp $AA
  jr c,opTLow
  cp $B1
  jr c,opTable
  cp $B4
  jr nc,opTHigh
  push hl
  call iRel
  jr c,synErr
  ld a,l
  pop hl
  sub l
  ld d,a
  ld a,c
  or $E0
  ld e,a
  ld a,100
  ret
opTable:
  push hl
  sub $AA        ; 0 to 6
  ld l,a
  ld h,0
  ld bc,OpPri
  add hl,bc
  ld a,(hl)      ; its priority
  pop hl
  ret

opTLow:
  cp $5C         ; \ ?
  ld a,122       ; its priority
  ret z
  xor a          ; not an operator
  ret

opTHigh:
  cp $DC         ; XOR?
  ld a,60
  ret z
  ld a,e
  cp $DD         ; MOD?
  ld a,121
  ret z
  xor a          ; not an operator
  ret

; Apply operation E to the two slots at
; the top: the result replaces the
; left one and the right is freed. Two
; strings take + and the relations,
; two numbers every operator, and a mix
; is TYPE MISMATCH. The runtime calls
; are BASEC's. Main registers change,
; but HL.

apply:
  push hl        ; the source
  ld b,e         ; the operation
  ld hl,(RT_CTX+8)
  ld de,-5
  add hl,de      ; the right slot
  ld (RT_CTX+8),hl
  ld c,(hl)      ; its tag
  inc hl
  ex de,hl       ; DE = its payload
  ld hl,-6
  add hl,de      ; the left's tag
  ld a,(hl)
  inc hl         ; HL = its payload
  cp c
  jr nz,apMix
  cp 2
  jr z,apWord
  or a
  jp z,apNum
  ld a,b
  cp $E0
  jr nc,apSCmp
  cp $AA         ; + joins
  jp nz,typeErr
  call ST_CAT    ; the left joined
  pop hl
  ret

apSCmp:
  and 7          ; the mask
  call ST_CMP    ; -1 or 0, tagged
  pop hl
  ret

; A word and an f32 go to WD_OP, as two
; words do. A string with a number is
; TYPE MISMATCH.

apMix:
  or c
  bit 0,a
  jp nz,typeErr
  ld a,b
  cp $AD
  jr z,aptOf
  cp $AE
  jr z,aptOf
  ld a,2
  ld (LastTag),a
  jr promote
apWord:
  ld a,b
  cp $AD
  jr z,aptOf
  cp $AE
  jr z,aptOf
  ld a,2
  ld (LastTag),a
  jp WD_OP
aptOf:
  xor a
  ld (LastTag),a
promote:
  call WD_F32
  ex de,hl
  call WD_F32
  ex de,hl
  jr apFloat
apNum:
  xor a
  ld (LastTag),a
apFloat:
  ld a,b
  cp $E0
  jr nc,apRel
  cp $AA         ; below + ?
  jr c,apIdm
  cp $AE         ; + - * / ?
  jr c,apbIn
  jr z,appOw     ; ^
  sub $AE
  cp 3
  jr c,apLog
  cp $2E
  ld a,3
  jr z,apLog
  ld a,1
  jr apDiv
apIdm:
  xor a          ; \ divides

apDiv:
  call F32IDM    ; carry: by zero
  jp c,DHOOK
  pop hl
  ret

apbIn:
  sub $AA        ; 0 to 3
  call F32BIN
  pop hl
  ret

apRel:
  and 7          ; the mask
  call F32CMP    ; -1 or 0
  pop hl
  ret

apLog:
  call F32LOG    ; AND, OR or XOR
  pop hl
  ret

appOw:
  call MF_POW
  pop hl
  ret

; One operand at HL into a new slot: a
; constant, a variable, a bracket, a
; sign or NOT and its operand, or a
; function. Return HL after it. Main
; registers change.

primary:
  ld a,(hl)      ; what it starts with
  cp BZVAR
  jp z,prVar
  cp 11
  jp z,prTiny
  cp BZVAR+2
  jp z,prsVar
  cp BZSTR
  jp z,prStr
  cp BZVAR+1
  jp z,priVar
  cp BZINT
  jp z,print16
  cp BZNUM
  jp z,prText
  cp BZF32
  jp z,prF32
  cp BZVAR+6     ; an array
  jp c,prArr
  cp '('         ; a bracket
  jp z,prbrack
  cp $AB         ; minus
  jp z,prMinus
  cp $AA         ; plus
  jp z,prPlus
  cp $A8         ; NOT
  jp z,prNot
  cp $D0         ; a negative &H
  jp z,prNegC
  cp $B4
  jr c,prNoMf
  cp $B7
  jp c,prfunc
  cp $BA         ; SQR to ATN, with
  jr c,prNoMf    ; RND among them
  cp $C2
  jp c,prMath
  jp z,prpeek    ; PEEK
  cp $CB         ; LEN to MID$
  jp c,prsFn

prNoMf:
  cp $CE         ; INP
  jp z,prInp
  cp $A5         ; FN
  jp z,prFn
  call pickTok
  DB    11
  DB    $E0,$CD,$D9 ; KEY( INKEY$ REG
  DB    $D1,$DE,$DB ; STRING$ HEX$
                    ; VARPTR
  DB    $B8,$B9,$D3 ; FRE POS ERR
  DB    $D4,0       ; ERL
  DW    noFunc,prErl
  DW    prErr,prPos,prFre
  DW    prvPtr,prHex,prStg
  DW    prReg,prKey,prHeld

noFunc:
  cp $B7         ; USR
  jp z,notImpl
  jp synErr      ; anything else

; A whole number: its word in a new
; slot, tagged a word, or an f32 when
; the value before it is an f32, as in
; K + 1, which would only make it f32
; later.

prTiny:
  inc hl
  ld a,(LastTag)
  or a
  jr z,tinyF
  call newWord
  ldi
  xor a
  ld (de),a
  ret
tinyF:
  ld a,(hl)
  inc hl
  push hl
  ld hl,byteNum
  ld (hl),a
  jp privf
byteNum:  DW    0
print16:
  inc hl
  ld d,h
  ld e,l
  inc hl
  inc hl
  push hl
  ex de,hl
  jp readInt
prText:
  inc hl
  ld b,(hl)      ; its length
  inc hl
  call newNum    ; DE = the slot
  push hl
  push bc
  push de        ; the value's place
  ld c,3         ; tokens and TABs
  call F32DEC    ; the value
  pop de         ; slot
  pop bc
  pop hl         ; text
  dec hl
  dec hl
  ld (hl),BZF32
  inc hl
  inc hl
  ld c,b
  ld b,0
  add hl,bc      ; cache
  ex de,hl
  ld bc,4
  ldir
  ex de,hl
  ret

prF32:
  inc hl
  ld c,(hl)
  ld b,0
  inc hl
  add hl,bc
  call newNum
  ldi
  ldi
  ldi
  ldi
  ret

; A string in the program: a descriptor
; for its bytes where they lie, which
; never move.

prStr:
  inc hl
  call newStr
  ld a,(hl)
  ldi            ; length
  ex de,hl
  ld (hl),e
  inc hl
  ld (hl),d
  ex de,hl
litEnd:
  ld c,a
  ld b,0
  add hl,bc
  ret

; An f32 variable: its cell copied.

prVar:
  inc hl
  ld a,(hl)      ; its slot
  inc hl
  push hl
  rst $18        ; HL = its cell
  call newNum    ; DE = a slot
  ld bc,4
  ldir           ; the value
  pop hl
  ret

; An integer variable: its word.

priVar:
  inc hl
  ld a,(hl)      ; its slot
  inc hl
  push hl
  rst $18        ; HL = its cell
readInt:
  ld a,(LastTag)
  or a           ; after an f32?
  jr z,privf
  call newWord   ; DE = a slot
  ldi            ; the word
  ldi
  pop hl
  ret

privf:
  call newNum    ; DE = a slot
  call I16F32    ; exactly
  pop hl
  ret

; A string variable: its descriptor.

prsVar:
  inc hl
  ld a,(hl)      ; its slot
  inc hl
  push hl
  call strCell   ; HL = its cell
  call newStr    ; DE = a slot
  ld bc,3
  ldir           ; the descriptor
  pop hl
  ret

; Replace the subscript with the element.

prArr:
  sub BZVAR+3    ; 0 f32, 1 int, 2 str
  ld c,a
  inc hl
  ld a,(hl)      ; its slot
  inc hl
  push hl
  rst $18        ; HL = its cell
  ex (sp),hl     ; kept, HL = source
  ld a,c
  push af        ; the kind
  call subS      ; B, DE = the first
  pop af
  ex (sp),hl     ; HL = the cell
  push af
  push de        ; the first slot
  call elSize
  call AR_ADR
  pop de
  pop af         ; LDI keeps the kind
  push de
  ldi
  ldi
  cp 1           ; integer
  jr z,praGot
  ldi
  cp 2           ; string
  jr z,praGot
  ldi
praGot:
  pop de
  ld hl,4
  add hl,de      ; past the first
  ld (RT_CTX+8),hl
  ex de,hl
  dec hl         ; its tag
  or a
  jr z,praOk
  xor 3
praOk:
  ld (hl),a
  ld (LastTag),a

  pop hl         ; the source
  ret

%include "SUBSCR.ASM"
