; A string function, or PEEK, FRE, POS
; or INP: push its token, a zero comma
; count and F1h, then its barrier.

xpSfunc:
  call xpPushC   ; the function
  xor a
  call xpPushC   ; no commas yet
  ld a,$F1
  call xpPushC   ; its marker
  call xpTake    ; past the token
  call xpChar
  cp '('         ; its bracket must
  jr nz,xpSynt   ; follow
  xor a          ; the barrier
  jp xpPrefix

; A string function's closing bracket.
; xpSFn makes its arguments one value.

xpFnCl:
  call xpPop     ; F1h
  call xpPop     ; the comma count
  inc a
  ld (XPARN),a   ; the argument count
  call xpPop     ; A = the function
  call xpSFn     ; emit it
  or a
  jr nz,xpResult
  jp xpArrDn     ; one value remains

; Push A, or end the whole parse with
; its status, leaving the caller's
; frame.

xpPushC:
  call xpPush
  or a
  ret z          ; pushed
  pop hl         ; not to the caller
  jr xpResult

; A comma. Inside an array's or a string
; function's brackets it ends a
; subscript or an argument. Outside any
; bracket it ends the expression, and
; inside any other bracket it is SYNTAX.

xpComma:
  call xpTop
  jp c,xpFinish  ; outside brackets
  or a           ; a barrier?
  jr z,xpComMb
  call xpDrop    ; emit the top one
  or a
  jr nz,xpResult
  jr xpComma

xpComMb:
  ld de,XPOPS    ; the stack's base
  push hl        ; the barrier's entry
  or a
  sbc hl,de      ; at the bottom?
  pop hl
  jp z,xpFinish  ; then a group's
  dec hl
  ld a,(hl)      ; the entry below it
  cp $F1         ; a string function?
  jr z,xpComMn
  cp $F0         ; an array?
  jp nz,xpFinish
  push hl        ; at its F0h
  call xpSubCv   ; a subscript ends
  pop hl
  or a
  jp nz,xpResult

xpComMn:
  dec hl         ; the comma count
  inc (hl)
  call xpTake    ; past the comma
  ld a,1         ; the next one is due
  jp xpValue     ; a value is due

; FN's closing bracket: pop its entry.
; xpFncall makes its one argument the
; function's value, so the value count
; is unchanged.

xpFnCls:
  call xpPop     ; F2h
  call xpPop     ; commas, always none
  call xpPop     ; kind, unused
  call xpPop     ; cell high byte
  ld (XPARCEL+1),a
  call xpPop     ; cell low byte
  ld (XPARCEL),a
  call xpFncall  ; emit the call
  or a
  jp nz,xpResult
  jp xpLoop

; An array's closing bracket. xpSubCv
; takes the last subscript. The entry is
; popped before xpArray is called, so it
; can tell the outermost array by an
; empty stack.

xpArrCl:
  call xpSubCv   ; the last subscript
  or a
  jp nz,xpResult
  call xpPop     ; F0h
  call xpPop     ; the comma count
  inc a
  ld (XPARN),a   ; subscripts
  call xpPop     ; element kind
  ld (XPARKND),a
  call xpPop     ; cell high byte
  ld (XPARCEL+1),a
  call xpPop     ; cell low byte
  ld (XPARCEL),a
  call xpArray   ; emit the element
  or a
  jp nz,xpResult

xpArrDn:
  ld a,(XPARN)   ; n values
  dec a
  ld b,a         ; become one
  ld a,(XpDepth)
  sub b          ; n-1 fewer
  ld (XpDepth),a
  jp xpLoop

; Skip the spaces and tabs in the span,
; and return A = the next byte, still
; unread, with HL at it. At the span's
; end A is 0 and HL has no meaning.
; Nothing past the span is read. BC and
; DE survive.

xpChar:
  ld a,(XpLeft)  ; the bytes left
  or a
  ret z          ; none: A = 0
  ld hl,(XpInput)
  ld a,(hl)      ; the next byte
  cp 32          ; a space
  jr z,xpSpace
  cp 9           ; a tab
  ret nz

xpSpace:
  call xpTake    ; skip it
  jr xpChar

; Consume the byte at XpInput, which the
; caller knows is in the span. AF and HL
; change.

xpTake:
  ld hl,(XpInput)
  inc hl         ; past it
  ld (XpInput),hl
  ld a,(XpLeft)  ; one byte fewer
  dec a
  ld (XpLeft),a
  ret

; Push byte A on the operator stack.
; Return A = 0, or 3 when all 256
; entries are in use. B survives; C, DE
; and HL change.

xpPush:
  ld c,a         ; the byte
  ld hl,(XpCount)
  ld a,h         ; 256 entries
  or a           ; already?
  jr nz,xpPFull
  ld de,XPOPS    ; the stack's base
  add hl,de      ; the free entry
  ld (hl),c
  ld hl,(XpCount)
  inc hl         ; one more
  ld (XpCount),hl
  xor a          ; pushed
  ret

xpPFull:
  ld a,3         ; the stack is full
  ret

; Look at the top entry. Carry set means
; the stack is empty, with A = 0.
; Otherwise carry is clear, A is the
; entry, Z is set for a barrier and HL
; holds its address. BC survives; DE
; may change.

xpTop:
  ld hl,(XpCount)
  ld a,h
  or l           ; empty?
  scf
  ret z          ; carry: empty
  dec hl         ; the top's index
  ld de,XPOPS
  add hl,de      ; its address
  ld a,(hl)
  or a           ; NC, Z: a barrier
  ret

; Pop the top entry into A. The stack
; must not be empty. BC survives; DE and
; HL change.

xpPop:
  call xpTop     ; A = the entry
  ld hl,(XpCount)
  dec hl         ; one fewer
  ld (XpCount),hl
  ret

; Pop the top operator and emit it
; through xpReduce, whose status A it
; returns. A binary one first lowers
; XpDepth by one, so xpReduce finds its
; right operand at XpDepth. Too few
; values is status 1. Main registers
; change.

xpDrop:
  call xpPop
  ld c,a         ; the operator
  call isUnFn    ; a function is unary
  jr c,xpUnary
  cp $D0         ; so is minus
  jr z,xpUnary
  cp $A8         ; and NOT
  jr z,xpUnary
  ld a,(XpDepth)
  cp 2           ; two operands?
  jr c,xpBadDep
  dec a          ; they become one
  ld (XpDepth),a
  jr xpCred

xpUnary:
  ld a,(XpDepth)
  or a           ; an operand?
  jr z,xpBadDep

xpCred:
  ld a,c         ; the operator
  jp xpReduce    ; its status is ours

xpBadDep:
  ld a,1         ; SYNTAX
  ret

; Return in A the priority of operator
; A: ^ 127, unary minus 125, * and /
; 123, \ 122, MOD 121, + and - 119,
; relations 100, NOT 90, AND 80, OR 70
; and XOR 60. A, B and F change.

xpPreC:
  cp $E0         ; a relation mask?
  jr c,xpPLook
  ld a,$E0       ; all share one

xpPLook:
  push hl
  ld hl,XpPTab
  ld b,XPPTABN   ; the operators

xpPLoop:
  cp (hl)        ; this one?
  inc hl
  jr z,xpPHit
  inc hl         ; past its priority
  djnz xpPLoop
  ld a,119       ; + or -
  pop hl
  ret

xpPHit:
  ld a,(hl)      ; its priority
  pop hl
  ret

; Each operator and its priority.

XpPTab:
  DB $5C,122     ; \
  DB $DD,121     ; MOD
  DB $DC,60      ; XOR
  DB $D0,125     ; unary minus
  DB $E0,100     ; relations
  DB $A8,90      ; NOT
  DB $AE,127     ; ^
  DB 175,80      ; AND, AFh
  DB $B0,70      ; OR
  DB $AC,123     ; *
  DB $AD,123     ; /
XPPTABN   EQU   ($-XpPTab)/2

; The parser's state, 11 bytes, just
; after its code: XpCEnd marks where the
; code ends. With XPOPS the parse uses
; 267 bytes.

XpCEnd:

; STR$ goes to xpAtom first, which
; takes STR$(V%) of an integer as one
; value. Status 6 declines it, and it
; is a string function as before.

xpStrAt:
  ld hl,(XpInput)
  ld a,(XpLeft)  ; the bytes left
  ld b,a
  call xpAtom    ; STR$(V%)?
  cp 6           ; declined?
  jp nz,xpAtRes  ; no: its status
  ld a,$C4       ; STR$ as a function
  jp xpSfunc
