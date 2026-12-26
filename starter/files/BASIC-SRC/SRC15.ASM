.xf32:
  call pXSel     ; slots, errors
  xor a          ; a literal alone
  call fTAddr    ; to T0?
  call pConst
  jr z,.xdone
  call f32Emit   ; the value in T0
  ld a,(RGCOUNT)    ; its type, 1 a
  dec a          ; string
  call rgType
  jr .xty

.xdone:
  xor a          ; a number

.xty:
  ld (XPRTYPE),a
  xor a          ; T0
  call fTAddr    ; DE = T0, slot 0's
  pop bc         ; B, HL after it
  pop hl
  xor a          ; Z, status 0
  ret

; A number at XPSOURCE for a statement
; that takes a word, A = 8, an address
; from -32768 to 65535 left in HL, or a
; byte, A = 9, left in A. A whole
; number alone is LD HL,n or, to 255,
; LD A,n. A word the range pipeline
; proves one is computed in HL. A byte
; is computed as an integer store
; computes its value, checked to fit a
; word, then LD A,H, OR A, JP NZ to
; ILLEGAL QUANTITY, unless it is proved
; a byte, and LD A,L. Else the f32
; code puts it in T0, made
; a word by F32ADR, LD HL,(T0), or a
; checked byte by F32I16, LD A,(T0). Z
; with HL after it; NZ, nothing
; emitted, when it is not recorded. A
; string is TYPE MISMATCH. Main
; registers change.

pArg:
  ld (PCTX),a    ; how it is taken
  ld hl,(XPSOURCE)  ; a whole number
  call intNum    ; alone?
  jr c,.agex     ; no
  call spendSt   ; the statement's end
  jr z,.agn      ; or a comma after it?
  cp ','
  jr nz,.agex    ; no

.agn:
  ld a,(PCTX)    ; a byte?
  cp 9
  jr z,.agnb
  rst $28        ; LD HL,n
  xor a          ; Z
  ret

.agnb:
  ld a,d         ; to 255?
  or a
  jr nz,.agex    ; no: checked
  ld a,$3E       ; LD A,n
  rst $08
  ld a,e
  rst $08
  xor a          ; Z
  ret

.agex:
  call pRec      ; recorded
  push hl        ; after it
  ld a,(RGCOUNT)    ; a string?
  dec a
  call rgType
  or a
  jp nz,typErr   ; refused
  ld a,4         ; the slots
  call xpSelect
  call setGo     ; errors, no reset yet
  call pInts     ; integers alone?
  jr nz,.agf     ; no: f32 code
  ld a,(PCTX)    ; a byte?
  cp 9
  jr z,.agb      ; yes: checked
  call pWord     ; a proven word?
  jr c,.agre     ; no
  jr .agw        ; in HL

.agb:
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  call nc,rgAdmit   ; the checks
  jr c,.agre     ; not provable
  call rgMark    ; truths in A
  ld a,(RGCOUNT)    ; the root's
  dec a          ; descriptor
  call rgFct
  ld a,(hl)      ; width and sign
  and $7F
  push af        ; to 8 bits unsigned?
  call rgEmit    ; the value in HL
  pop af
  cp 9
  jr c,.agl      ; a byte: LD A,L
  rst $18        ; LD A,H: OR A: JP NZ
  DB 3,$7C,$B7,$C2
  ld de,(NOUTERR)   ; ILLEGAL QUANTITY
  call wordOut

.agl:
  ld a,$7D       ; LD A,L
  rst $08
  jr .agok

.agw:
  call rgEmit    ; the value in HL
  jr .agok

.agre:
  call pRec      ; again, unrewritten

.agf:
  ld a,(FNMODE)  ; a DEF body keeps
  or a           ; the caller's
  call z,xpEmpty    ; else RST 5
  call f32Emit   ; the value in T0
  call intHooks  ; the conversions
  xor a          ; LD HL,T0
  call fLdHl
  rst $18        ; LD D,H: LD E,L
  DB 2,$54,$5D
  ld a,(PCTX)    ; a byte?
  cp 9
  ld de,I6_ADR   ; a word: F32ADR
  jr nz,.agfw
  ld de,I6_TOI   ; a byte: F32I16
  call i16Call
  xor a          ; LD A,(T0+1)
  call fTAddr
  inc de
  ld a,$3A
  call emitW
  rst $18        ; OR A: JP NZ,hook
  DB 2,$B7,$C2
  ld de,(NOUTERR)
  call wordOut
  xor a          ; LD A,(T0)
  call fTAddr
  ld a,$3A
  call emitW
  jr .agok

.agfw:
  call i16Call   ; CALL F32ADR
  xor a          ; LD HL,(T0)
  call fTAddr
  ld a,$2A
  call emitW

.agok:
  pop hl         ; after it
  xor a          ; Z
  ret

; The evaluation slots, which hold the
; temporaries, errors, and the slot
; top reset, RST 5. Main registers
; change.

pXSel:
  ld a,4         ; the slots
  call xpSelect
  call setGo     ; errors
  ld a,(FNMODE)  ; a DEF body keeps
  or a           ; the caller's
  ret nz
  jp xpEmpty     ; RST 5

; An assignment's target or a DIM item,
; the array's name at XPSOURCE and the
; source cut after its bracket: XPAMODE
; 1 pushes the element's address, 2
; makes the array. An integer array's
; one integer subscript is computed in
; HL, or loaded into DE when it is a
; literal or a variable, and AR_ONE
; gives the address. Two integer
; subscripts are emitted as the value
; of the element, with RGADR set, so
; AR_TWO's address is left in HL. Else
; F32LET.ASM's element code, which ends
; with AR_ADR or AR_DIM. Z with A = 0.
; Main registers change.

pArr:
  call pRec      ; recorded
  ld a,(XPAMODE)    ; DIM?
  dec a
  jp nz,.arf     ; DIM: the f32 code
  ld a,(RGCOUNT)    ; the root
  dec a
  call rgOp      ; its operation
  cp RG_E2       ; two int subscripts?
  jr z,.ar2
  cp RG_ELEM     ; one int subscript?
  jp nz,.arf     ; no
  ld a,(RGCOUNT)    ; the root
  dec a
  ld (RGCOUNT),a    ; dropped
  call rgValA    ; DE = the cell
  push de        ; kept
  call pInts     ; integers alone?
  jr nz,.arre    ; no
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  call nc,rgAdmit   ; narrowed
  jr c,.arre     ; not provable
  call rgMark    ; truths in A
  ld a,(RGCOUNT)    ; one record?
  dec a
  jr nz,.arc     ; no: computed
  call rgOp      ; record 0's operation
  cp RG_CONST    ; a literal?
  jr nz,.arv     ; no: a variable
  xor a          ; record 0
  call rgValA    ; DE = it
  ld a,$11       ; LD DE,n
  call emitW
  jr .arcl       ; then the cell

.arv:
  xor a          ; record 0
  call rgCell    ; DE = its cell
  ld a,$ED       ; LD DE,(cell)
  rst $08
  ld a,$5B
  call emitW
  jr .arcl       ; then the cell

.arc:
  call rgEmit    ; the subscript in HL
  ld a,$EB       ; EX DE,HL
  rst $08

.arcl:
  pop de         ; the cell
  ld a,$21       ; LD HL,cell
  call emitW
  ld hl,(NOUTARR)   ; CALL AR_ONE
  ld de,AR_ONE
  call callRel
  ld a,$E5       ; PUSH HL
  rst $08
  xor a          ; Z, status 0
  ret

.ar2:
  call pInts     ; integers alone?
  jr nz,.arf     ; no: the f32 code
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  call nc,rgAdmit   ; narrowed
  jr c,.ar2re    ; not provable
  call rgMark    ; truths in A
  ld a,1         ; the root's address
  ld (RGADR),a
  call rgEmit    ; in HL
  xor a          ; values again
  ld (RGADR),a
  ld a,$E5       ; PUSH HL
  rst $08
  xor a          ; Z, status 0
  ret

.ar2re:
  call pRec      ; again, unrewritten
  jr .arf        ; the f32 code

.arre:
  pop de         ; drop the cell
  call pRec      ; again, unrewritten

.arf:
  ld a,(XPAMODE)    ; 1 or 2
  add a,4        ; F32MD 5 or 6
  ld (PCTX),a
  call f32Emit   ; the code
  xor a          ; Z, status 0
  ret

; The value of an assignment to an
; integer element, at HL after its =,
; the element's address pushed by the
; code: when it is an integer proven to
; fit, computed in HL and stored with
; POP DE, EX DE,HL, LD (HL),E, INC HL
; and LD (HL),D, then on to the next
; statement, dropping our return.
; Otherwise return with HL there and
; nothing emitted, for fXprAny. Main
; registers change.

pLetE:
  rst $20        ; past spaces
  ld (XPSOURCE),hl  ; its start
  push hl        ; kept
  ld a,1         ; an integer store
  ld (PCTX),a
  call pRec      ; recorded
  call spendSt   ; nothing after it?
  jr nz,.len     ; more follows
  push hl        ; the cursor
  call pFdiv     ; / rounded down?
  call pInts     ; integers alone?
  jr nz,.len2    ; no
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  call nc,rgAdmit   ; the checks
  jr c,.len2     ; not provable
  call rgMark    ; truths in A
  call rgEmit    ; the value in HL
  rst $18        ; POP DE: EX DE,HL and
  DB 5,$D1,$EB,$73,$23,$72
  pop hl         ; the cursor
  pop af         ; drop the start
  pop af         ; and our return
  jp nextStmt    ; done

.len2:
  pop hl         ; drop the cursor

.len:
  pop hl         ; the start
  ret            ; the other path
