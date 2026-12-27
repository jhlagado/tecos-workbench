; Read a call name at HL, after spaces,
; and find its cell: CLCELL. A string
; name, or a bracket after it, is
; SYNTAX. Marks the support block as
; needed. HL ends after the name. Main
; registers change.

cName:
  rst $20
  call nameKs    ; DE = the name
  cp 2           ; a string?
  jp z,synErr
  call cCell     ; DE = its cell
  ld (CLCELL),de
  ld a,(hl)
  cp '('         ; not an array
  jp z,synErr
  ld a,1         ; the support block
  ld (CALLON),a
  jp setGo       ; and the error raise

; Read a whole number 0 to 255 at HL:
; A and E hold it, HL is after it. No
; number, or a larger one, is SYNTAX.
; Main registers change.

cNum:
  call edLine    ; DE = the number
  jp c,synErr
  ld a,d
  or a           ; above 255?
  jp nz,synErr
  ld a,e         ; the number
  ret

; Read a register name at HL and the =
; after it. CLROFF is its argument's
; offset in the block, CLRKND 0 for a
; byte and 1 for a word, and its bit is
; set in CLMASK. HL ends after =.
; Anything else is SYNTAX. Main
; registers change.

clReg:
  ld d,(hl)      ; the first letter
  inc hl
  ld a,(hl)
  cp 'A'         ; a second letter?
  jr c,clrOne
  cp 'Z'+1
  jr nc,clrOne
  ld e,a
  inc hl         ; past it
  jr clrFind

clrOne:
  ld e,' '       ; one letter only

clrFind:
  push hl        ; the source cursor
  ld hl,CArgTab  ; the argument names
  call regFind   ; HL at its entry
  jp nz,synErr
  ld a,(hl)
  ld (CLROFF),a  ; its offset
  inc hl
  ld a,(hl)
  ld (CLRKND),a  ; byte or word
  inc hl
  ld a,(CLMASK)
  or (hl)        ; its mask bit
  ld (CLMASK),a
  pop hl
  call expect    ; then =
  DB $B2
  ret

; Find the name D, E in the table at HL,
; five bytes an entry, two of them the
; name, ended by a zero. Z and HL at
; the entry's third byte when found, NZ
; when not. A and HL change.

regFind:
  ld a,(hl)
  or a           ; the table's end?
  jr z,regNone
  cp d           ; the first letter?
  inc hl
  jr nz,regNext
  ld a,(hl)
  cp e           ; and the second?
  inc hl
  ret z          ; found

  dec hl         ; back to the second

regNext:
  inc hl         ; the next entry is
  inc hl         ; four bytes on
  inc hl
  inc hl
  jr regFind

regNone:
  inc a          ; NZ: not found
  ret

; Emit EDh, then opcode A and the
; support block's address plus C, as
; csemw does. A and DE change.

csemed:
  push af
  ld a,$ED       ; the prefix
  rst $08
  pop af

; Emit opcode A then the support block's
; address plus C. A and DE change.

csemw:
  push af        ; the opcode
  ld a,c
  call csAddr    ; DE = the address
  pop af
  rst $28     ; opcode and word
  ret

; DE = the support block's address plus
; A. Only DE changes.

csAddr:
  push hl
  ld hl,(CSBASE)
  ld e,a         ; the offset
  ld d,0
  add hl,de      ; the address
  ex de,hl
  pop hl         ; HL as it was
  ret

; Emit CALL F32ADR, which turns the f32
; at HL into a word at DE. Main
; registers change.

cladr:
  ld a,$CD       ; CALL
  rst $08
  ld de,I6_ADR
  call i16Word   ; its address
  ret

; REG's ("name") with HL at the token,
; the tail kept after it: C the
; register's offset in the support
; block, which is selected, and B its
; kind, 0 a byte, 1 a word and 2 the
; carry. Any other name is SYNTAX. Main
; registers change.

regArg:
  inc hl         ; past REG
  call expect
  DB '('
  rst $20
  cp 34          ; a string literal
  jp nz,synErr
  call qLit
  call expect
  DB ')'
  call xpATail   ; the tail after it
  ld a,(LITLEN)
  dec a          ; one or two letters
  cp 2
  jp nc,synErr
  ld hl,(LITPTR)
  ld a,(hl)
  and $DF        ; as a capital
  ld d,a
  ld e,' '
  ld a,(LITLEN)
  dec a          ; a second letter?
  jr z,xpRGone
  inc hl
  ld a,(hl)
  and $DF        ; as a capital
  ld e,a

xpRGone:
  ld hl,CRegTab  ; the result names
  call regFind
  jp nz,synErr
  ld c,(hl)      ; its offset
  inc hl
  ld b,(hl)      ; its kind
  ld a,1         ; the support block
  ld (CALLON),a
  ret

; Emit the support block, before the
; runtime, if anything used it. Pass 1
; fixes its address and pass 2 must find
; it there, else changed, as must its
; size. Main registers change.

callsUp:
  ld a,(CALLON)
  or a           ; anything to emit?
  ret z
  ld hl,(POS)
  ld a,(PASS)
  cp 1           ; pass 1 fixes it
  jr nz,csChk
  ld (CSBASE),hl
  jr csGo

csChk:

; Pass 1's address.

  ld de,(CSBASE)
  or a
  sbc hl,de      ; the same address?
  jp nz,changed

; REGSAVE: LD (HL word),HL, PUSH AF, POP
; HL, LD (AF word),HL, LD (BC word),BC,
; LD (DE word),DE and RET.

csGo:
  ld c,CRHL
  ld a,$22       ; LD (HL word),HL
  call csemw
  rst $18        ; PUSH AF, POP HL
  DB 2,$F5,$E1
  ld c,CRAF
  ld a,$22       ; LD (AF word),HL
  call csemw
  ld c,CRBC
  ld a,$43       ; LD (BC word),BC
  call csemed
  ld c,CRDE
  ld a,$53       ; LD (DE word),DE
  call csemed
  ld a,$C9       ; RET
  rst $08

; ARRADR: a zero block is not yet
; dimensioned, ILLEGAL QUANTITY. Else
; skip the count, the size and the n
; bound words: LD A,H, OR L, JP Z,the
; hook, LD A,(HL), ADD A,A, ADD A,2,
; LD E,A, LD D,0, ADD HL,DE and RET.

  rst $18
  DB 2,$7C,$B5
  ld c,CSIQ
  ld a,$CA       ; JP Z,the hook
  call csemw
  rst $18
  DB 9,$7E,$87,$C6,2,$5F,$16,0,$19,$C9

; The two error hooks, at the line
; running.

  ld hl,CufMsg   ; UNDEF'D FUNCTION
  ld b,CUFLEN
  call ngenhed
  ld hl,NiqMsg   ; ILLEGAL QUANTITY
  ld b,NIQLEN
  call ngenhed

; The register and argument words.

  ld b,CSLEN-CRAF

csZero:
  xor a          ; a zero byte
  rst $08
  djnz csZero
  ld hl,(POS)    ; the block's end
  ld de,(CSBASE)
  or a
  sbc hl,de      ; its whole size
  ld de,CSLEN
  sbc hl,de      ; as laid out above?
  ret z
  jp changed

; The argument registers: the name, the
; offset of its word or byte, the kind,
; 0 byte and 1 word, and its mask bit.

CArgTab:  DB    "A ",CTA,0,1
          DB    "B ",CTBC+1,0,2
          DB    "C ",CTBC,0,2
          DB    "D ",CTDE+1,0,4
          DB    "E ",CTDE,0,4
          DB    "H ",CTHL+1,0,8
          DB    "L ",CTHL,0,8
          DB    "BC",CTBC,1,2
          DB    "DE",CTDE,1,4
          DB    "HL",CTHL,1,8
          DB    0

; The result registers: the name, the
; offset, the kind, 0 byte, 1 word and
; 2 the carry, and a spare byte.

CRegTab:  DB    "A ",CRAF+1,0,0
          DB    "F ",CRAF,0,0
          DB    "B ",CRBC+1,0,0
          DB    "C ",CRBC,0,0
          DB    "D ",CRDE+1,0,0
          DB    "E ",CRDE,0,0
          DB    "H ",CRHL+1,0,0
          DB    "L ",CRHL,0,0
          DB    "AF",CRAF,1,0
          DB    "BC",CRBC,1,0
          DB    "DE",CRDE,1,0
          DB    "HL",CRHL,1,0
          DB    "CY",CRAF,2,0
          DB    0

; VARPTR(v): the address of variable v,
; or of an array element, as a signed
; number, -32768 to 32767, as Level II
; gives it. The parser opens VARPTR( as
; a function; a name directly inside it
; comes to xpAVar, and an array's
; element to xpArVp. VPDONE says one
; did, so xpSfVar can refuse any other
; argument.

; Z when the name at HL is the first
; thing inside VARPTR(, looking back
; past spaces for ( and the token. Only
; A changes.
