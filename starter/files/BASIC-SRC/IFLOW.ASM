; IF...THEN...ELSE and ON...GOTO or
; GOSUB. A false condition skips to the
; statements after the IF's ELSE, or to
; the next line when it has none, as
; Level II BASIC does. An ELSE pairs
; with the nearest IF before it that has
; no ELSE yet, and reaching one ends the
; line.

; An IF that has an ELSE takes a
; statement key, as INPUT does, and
; ELSE records its code's address in
; that key's symbol row in pass 1. Pass
; 2 reads it back for the IF's jump.
; ELSTK holds the keys of IFs waiting
; for their ELSE, at most eight, and
; ELSDEP how many. Each line starts
; with none.

; Compile IF with HL after its token.
; The code tests the condition's f32
; value and jumps to its ELSE's code,
; or the next line's, when it is zero.
; A numeric condition PIPE.ASM takes is
; compiled there instead.
; THEN followed by digits, or GOTO, is
; a GOTO. THEN followed by statements
; continues the line. Anything else is
; SYNTAX. Main registers change.

; pIf continues here with the false
; jumps already in its code.

ifAfter:
  rst $20
  cp $A7         ; THEN
  jr z,ifThen
  cp $89         ; IF ... GOTO line
  jp nz,synErr
  inc hl         ; past GOTO
  jp tryGoto

ifThen:
  inc hl         ; past THEN

; After THEN or ELSE: a line number or
; label is a GOTO, and anything else is
; the statements of that branch. A name
; that starts an assignment is no label.

ifTail:
  rst $20
  cp '0'         ; a line number?
  jp c,statemen
  cp '9'+1
  jp c,tryGoto   ; THEN 100 is GOTO 100
  call nmNotDig  ; a letter?
  jp nc,statemen
  call lbSet     ; a variable to set?
  jp nz,tryGoto  ; no: a label
  jp statemen    ; statements follow

; Compile ELSE with HL after its token.
; The true branch before it ends with a
; jump to the next line. The nearest
; waiting IF's false jump lands after
; that jump, and the address is recorded
; under its key. An ELSE with no IF
; waiting is a syntax error. A number
; or label after ELSE is a GOTO. Main
; registers change.

tryElse:
  push hl
  call nextLine  ; DE = next line
  ld a,$C3       ; JP: the branch ends
  rst $28
  ld a,(ELSDEP)
  or a           ; an IF to pair with?
  jp z,synErr
  dec a          ; the nearest one
  ld (ELSDEP),a
  call elEntry   ; HL = its key's entry
  ld e,(hl)
  inc hl
  ld d,(hl)      ; its key
  call sKey

; Pass 1 records POS for the IF's jump.
; Pass 2 checks it, or it is changed.

  call fnSetEnd

  pop hl
  jr ifTail

; Find the ELSE that pairs with an IF,
; from HL after its condition. Each IF
; met on the way takes the next ELSE
; first. Return Z with HL at the ELSE,
; or NZ when the line or a REM ends
; first. A, B and HL change.

elMatch:
  ld b,0         ; no nested IFs yet

elmLoop:
  ld a,(hl)
  or a           ; the line's end?
  jr z,elmNone
  inc hl
  cp $8F         ; REM: text to the end
  jr z,elmNone
  cp $8B         ; a nested IF
  jr nz,elmElse
  inc b

elmElse:
  cp $CC         ; an ELSE?
  jr nz,elmLoop
  dec b          ; a nested IF's, while
  jp p,elmLoop   ; B stays 0 or more
  dec hl         ; back to the ELSE
  xor a          ; Z: found
  ret

elmNone:
  or 1           ; NZ: none
  ret

; Give the IF a new statement key, push
; it for its ELSE and return DE, the
; address of the ELSE's code that pass 1
; recorded, which is zero in pass 1.
; Return Z. A ninth waiting IF is
; capacity. HL survives, BC and A
; change.

elPush:
  push hl
  ld a,(ELSDEP)
  cp 8           ; ELSTK's eight keys
  jp nc,capacity
  inc a
  ld (ELSDEP),a
  dec a          ; the new entry
  call elEntry   ; HL = its entry
  call blkKey    ; next statement key
  ld (hl),e
  inc hl
  ld (hl),d
  call sKey      ; fnEnd finds it
  call fnEnd     ; DE = its ELSE's code
  pop hl
  xor a          ; Z for the caller
  ret

; Return HL at ELSTK entry A. DE
; changes.

elEntry:
  add a,a        ; two bytes each
  ld l,a
  ld h,0
  ld de,ELSTK
  add hl,de      ; its entry
  ret

; Return DE, the address of the code for
; the line after the current one, or of
; the application's exit when it is the
; last line. Pass 1 has no entry for
; later lines yet, so it always gives
; the exit, which only fills space. HL
; and the flags change.

nextLine:
  ld a,1         ; mark the next body
  ld (NeedNext),a
  ld hl,(LCURSOR)
  ld de,(NEND)   ; the table's low end
  or a
  sbc hl,de      ; any entry below?
  jr z,nextLast

; Entries are four bytes, the line
; number then its code's address, and
; the next line's entry is below.

  ld hl,(LCURSOR)
  dec hl
  dec hl         ; its address word
  ld e,(hl)
  inc hl
  ld d,(hl)      ; the next line's code
  ret

nextLast:
  ld de,(APPXIT)
  ret            ; the program's exit

; Compile ON expr GOTO or GOSUB and its
; line list, with HL after ON, or pass
; ON error to tryOnErr. The code floors
; the value to an integer. 1 to n
; selects a line, and 0 or more than n
; goes on to the next statement. A
; value outside 0 to 255 is ILLEGAL
; QUANTITY. Each line is looked up at
; compile time, so each entry jumps
; straight to its code. Main registers
; change.

tryOn:
  rst $20
  cp $D3         ; ON error?
  jp z,tryOnErr
  cp $E1         ; CHANGE
  jp z,waOnChg
  call fXpr      ; selector to slot 0
  push hl        ; after the selector
  push de        ; the slot's value
  call selCv     ; the conversions
  pop de
  call ldHlw        ; LD HL,slot

; LD D,H and LD E,L, so F32I16 writes
; the integer over the f32 value, then
; CALL F32I16.

  rst $18
  DB 3,$54,$5D,$CD
  push de        ; the slot's value
  ld de,I6_TOI
  call i16Word   ; its address
  pop de
  ld a,$2A       ; LD HL,(slot)
  rst $28

; LD A,H, OR A and JP NZ to ILLEGAL
; QUANTITY refuse a high byte, so a
; negative value too.

  rst $18
  DB 3,$7C,$B7,$C2
  ld de,(NOUTERR)
  call wordOut
  ld a,$7D       ; LD A,L: the selector
  rst $08
  call xpEmpty   ; reset the slot top
  pop hl         ; after the selector
  rst $20
  inc hl         ; past GOTO or GOSUB
  cp $89         ; GOTO
  jr z,onGoto
  cp $8D         ; GOSUB
  jp nz,synErr
  call setCtrl   ; frames need control

; Each GOSUB entry is 15 bytes, so the
; return point after the table follows
; from the number of lines listed.

  call onCount   ; B = lines listed
  ld hl,(POS)
  ld de,15

onSize:
  add hl,de      ; one entry
  djnz onSize
  ld (ONCONT),hl
  pop hl         ; the list's start

onGsub:
  call onDest    ; DE = line's code
  push hl        ; the list cursor

; DEC A, then JR NZ over the 12 bytes
; to the next entry.

  rst $18
  DB 3,$3D,$20,12
  push de        ; the line's code
  ld de,(ONCONT)
  call ldHlw        ; LD HL,return point
  ld de,(RowRef)
  call ldDew     ; LD DE,location

; CALL CT_PSR, the push that takes the
; return point and line in HL and DE,
; then JP to the line's code.

  ld a,$CD       ; CALL
  ld de,CT_PSR
  call emitCt
  pop de         ; the line's code
  ld a,$C3       ; JP line
  rst $28
  pop hl
  call onNext    ; another line?
  jr z,onGsub
  jp nextStmt

onGoto:
  call onCount   ; the count is unused
  pop hl         ; the list's start

onGLoop:
  call onDest    ; DE = line's code

; DEC A, then JP Z to the line's code.

  rst $18
  DB 2,$3D,$CA
  call wordOut        ; the line's code
  rst $20
  cp $8F         ; REM after the list?
  jr z,onGRem
  call onNext    ; another line?
  jr z,onGLoop
  jp nextStmt

; As in BASIC, a selected line is
; reached, and going on to the REM is
; SYNTAX when the program runs.

onGRem:
  ld hl,CsynMsg
  ld b,CSYNLEN
  call ngenhed   ; code that raises it
  jp scan

; Count the lines listed at HL into B,
; one more than the commas before the
; statement's end. The list's start is
; left on the stack, under the return
; address, for the caller to pop. Its
; form is checked as it is compiled. A,
; B, DE and HL change.

onCount:
  pop de         ; the return address
  push hl        ; the list's start
  push de
  ld b,1         ; at least one line

onCLoop:
  ld a,(hl)
  call endsT     ; statement end?
  ret z
  cp ','         ; another line follows
  jr nz,onCSkip
  inc b

onCSkip:
  inc hl
  jr onCLoop

; Read the line number or label at HL,
; after spaces, and return DE, the
; address of its code, with HL after it.
; Missing digits mean line 0, as for
; GOTO. A number of 64000 or more is
; SYNTAX, and in pass 2 a line that is
; not there is UNDEF'D STATEMENT. In
; pass 1 a later line gives zero. Labels
; do the same. Main registers change.

onDest:
  rst $20
  call nmNotDig  ; a letter?
  jr c,onLabel
  or a           ; a keyword cannot
  jp m,synErr    ; mean line zero
  ld de,0        ; no digits: line 0
  cp '0'         ; a digit?
  jr c,onDLook
  cp '9'+1
  jr nc,onDLook
  call edLine    ; DE = line number
  jp c,synErr    ; 64000 or more

onDLook:
  push hl        ; after the digits
  call lLookup   ; HL = its code
  call nc,bkLoop
  jr nc,onDFound
  ld a,(PASS)
  cp 2           ; pass 2 has every line
  jp z,underR

onDFound:
  ex de,hl       ; DE = code address
  pop hl
  ret

onLabel:
  call lbCell    ; DE = its code
  ld a,d
  or e           ; met yet?
  jp nz,bkLoop
  ld a,(PASS)
  dec a          ; pass 2 has met all
  ret z
  jp underR

; After a line number, skip spaces and
; return Z with HL past a comma when
; another line follows, or NZ at the
; statement's end. Anything else is
; SYNTAX. A changes.

onNext:
  rst $20
  cp ','         ; another line?
  jr nz,onEnd
  inc hl         ; past the comma
  ret            ; Z: another line

onEnd:
  call endsT     ; statement end?
  jp nz,synErr

onDone:
  or $FF         ; NZ: list complete
  ret

; A block boundary occupies a whole
; crunched row. Only a leading IF can
; open a block. ELSEIF has its own
; token even in an unreachable arm.

blkRow:
  xor a
  ld (BlkMode),a
  rst $20
  cp $E4         ; DO
  jp z,doRow
  cp $E5         ; LOOP
  jp z,doRow
  cp $8B
  jr z,blkIf
  cp $CC
  jr z,blkElse
  cp $80
  jr z,blkEnd
  cp $E3         ; ELSEIF
  jp nz,blkPlain
  inc hl
  push hl
  call blkSkip
  pop hl
  ld a,2
  ld (BlkMode),a
  call genCtx
  jp pIf

blkVar:
  pop hl
  jp blkPlain

blkIf:
  ld a,1
  ld (BlkMode),a
  jp blkPlain

blkElse:
  inc hl
  rst $20
  or a
  jp nz,synErr
  call blkSkip
  jp scan

blkEnd:
  push hl
  inc hl
  rst $20
  cp $8B
  jr nz,blkVar
  pop de
  inc hl
  rst $20
  or a
  jp nz,synErr
  call ifTop
  call blkBind
blkExit:
  call blkTop
  call exitKey
  call fnSetEnd
  ld hl,BlkDepth
  dec (hl)
  jp scan

; Frame words hold the pending false
; target, common exit, source number
; and physical row. A zero false key
; marks ELSE. Statement keys resolve
; forward jumps in the existing two
; passes.

blkTop:
  ld a,(BlkDepth)
  or a
  jp z,synErr
  dec a
blkAt:
  ld e,a
  add a,a
  add a,e
  add a,a
  add a,a
  ld e,a
  ld d,0
  ld ix,BlkStack
  add ix,de
  ret

; Return the next statement key in DE.
; All other registers and flags survive.

blkKey:
  ld de,(INSTMT)
  inc de
  ld (INSTMT),de
  ret

; Success skips remaining arms. The
; previous false test lands after JP.

ifTop:
  call blkTop
  ld a,(ix+8)
  or a
  jp nz,synErr
  ret

blkSkip:
  call ifTop
  ld a,(ix+0)
  or (ix+1)
  jp z,synErr
  call doExit
  ld a,$C3
  rst $28
  call blkTop
blkBind:
  ld e,(ix+0)
  ld d,(ix+1)
  ld a,d
  or e
  ret z
  xor a
  ld (ix+0),a
  ld (ix+1),a
  call sKey
  jp fnSetEnd

; HL at THEN or GOTO. Return Z and
; DE for a block, NZ and the original
; cursor for an inline condition.

blkTest:
  push hl
  ld a,(hl)
  cp $A7
  jr nz,bInline
  inc hl
  rst $20
  or a
  jr nz,bInline  ; REM or more code

; An empty arm after a label, colon
; or another IF still belongs to the
; inline statement. Only the first
; IF on an unlabelled row can open.

  ld a,(STMTID)
  dec a
  jr nz,bInline
  ld a,(BlkMode)
  or a
  jr nz,blkOpen
bInline:
  pop hl
  ld a,(BlkMode)
  cp 2
  jp z,synErr
  ret

blkOpen:
  pop hl
  dec a          ; opening IF or ELSEIF?
  jr nz,blkNext
  call blkPush
  jr blkNext
blkPush:
  ld hl,BlkDepth
  ld a,(hl)
  cp 8
  jp nc,capacity
  inc (hl)
  call blkTop
  call blkKey
  ld (ix+2),e
  ld (ix+3),d
  ld de,(NUMBER)
  ld (ix+4),e
  ld (ix+5),d
  ld de,(PHYSLN)
  ld (ix+6),e
  ld (ix+7),d
  xor a
  ld (ix+8),a
  ld (ix+11),a
  ret
blkNext:
  call blkTop
  call blkKey
  ld (ix+0),e
  ld (ix+1),d
  call sKey
  call fnEnd
  xor a
  ret

blkCheck:
  ld a,(BlkDepth)
  or a
  ret z
  call blkTop
  ld e,(ix+4)
  ld d,(ix+5)
  ld (NUMBER),de
  ld e,(ix+6)
  ld d,(ix+7)
  ld (PHYSLN),de
  jp synErr
