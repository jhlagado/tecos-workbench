; The expression pipeline's front end.
; Every numeric value an assignment,
; IF, PRINT or a statement's argument
; takes is recorded once, by pRec, in
; reverse Polish order: integer and f32
; values and literals, integer
; elements, the operators and the
; functions of one f32. Then:
;
; - all integer: the range pipeline's
;   rewrites, analysis and checks, and
;   code in HL or C:HL;
; - else, or when that cannot prove
;   it, F32LET.ASM's code on the
;   values, the recording taken again
;   without rewrites, which are exact
;   for integers alone.
;
; A value too long for RGRECS is
; FORMULA TOO COMPLEX. PCTX says how
; the value is used, as F32LET.ASM
; lists.

; Record the value at XPSOURCE, with HL
; and B after it and Z. A parser
; failure is its error, as xpStat
; gives it. Main registers change.

pRec:
  xor a          ; zero
  ld (RGCOUNT),a    ; no records yet
  ld (RGK),a     ; no f32 literals
  ld (RGADR),a   ; values, not places
  call xpSpan    ; HL, B = the rest
  call xpParse   ; A = its status
  ld c,a         ; the status
  ld a,c         ; the status
  or a           ; Z: accepted
  ret z          ; with HL and B
  jp xpStat      ; else its error

; Z when every record is an integer
; step, an integer element of two
; subscripts among them, else NZ. A, B
; and HL change.

pInts:
  ld a,(RGCOUNT)    ; the count
  ld b,a         ; records

.inlp:
  ld a,b         ; the next one down
  dec a          ; its index
  rst $10      ; its operation
  cp RG_E2       ; two subscripts?
  jr z,.innx     ; an integer's
  cp RG_FVAR     ; an f32 step?
  jr nc,.inno    ; yes

.innx:
  djnz .inlp     ; the rest
  xor a          ; Z: integers alone
  ret

.inno:
  or a           ; NZ, as RG_FVAR > 0
  ret

; Z when the value's type is the
; target's: a string for PCTX 7, else a
; number. A changes.

pTyOk:
  push hl        ; kept
  ld a,(RGCOUNT)    ; the root
  dec a
  call rgType    ; 1 a string
  ld l,a
  ld a,(PCTX)    ; a string target?
  cp 7
  ld a,1
  jr z,.tyc
  xor a          ; a number

.tyc:
  cp l           ; the same?
  pop hl
  ret

; For an integer target: a root / of
; integers becomes RG_IFDV, I16DIV's,
; which rounds down as the store rounds
; the f32 quotient. A, B and HL change.

pFdiv:
  ld a,(RGCOUNT)    ; the root
  dec a
  rst $10      ; HL at its record
  cp RG_FDIV     ; /?
  ret nz         ; no
  ld (hl),RG_IFDV   ; rounded down
  call pInts     ; integers alone?
  ret z          ; yes: kept
  ld a,(RGCOUNT)    ; else / again
  dec a
  call rgRec     ; HL at the root
  ld (hl),RG_FDIV
  ret

; Prove an integer value whose root is
; not narrowed: a word, as IF, PRINT,
; an f32 target and fXpr take it.
; Carry when it is not one. Then mark
; it, ready for rgEmit. Main
; registers change.

pWord:
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  ret c          ; not provable
  ld a,1         ; the root is not
  ld (RGCOND),a  ; narrowed
  ld a,(RGCOUNT)    ; the count
  dec a          ; the root
  call rgFits    ; a word?
  call nc,rgAdmit   ; the checks
  ld a,0         ; RGCOND cleared,
  ld (RGCOND),a  ; carry kept
  ret c          ; not provable
  jp rgMark      ; truths in A

; Emit the store of HL as an f32 at DE:
; LD (DE),HL, LD HL,DE, LD D,H, LD E,L
; and CALL I16F32, which reads the word
; first, so it works in place. Main
; registers change.

pToF:
  call intHooks  ; the conversions
  push de        ; the place
  ld a,$22       ; LD (place),HL
  rst $28     ; emitted
  pop de         ; the place
  call ldHlw        ; LD HL,place
  rst $18        ; LD D,H: LD E,L
  DB 2,$54,$5D
  ld de,I6_TOF   ; CALL I16F32
  jp i16Call     ; relocated

; When the value is one integer
; variable, constant or f32 literal,
; emit its f32 at DE with Z: LD HL,cell,
; LD DE,place and CALL I16F32 for a
; variable; a literal's f32 bytes, LD
; HL, LD (DE),HL, LD HL and LD
; (DE+2),HL.
; Else NZ with nothing emitted. Main
; registers change.

pConst:
  ld a,(RGCOUNT)    ; one record?
  dec a
  ret nz         ; no
  push de        ; the place
  rst $10      ; record 0's operation
  cp RG_LOAD     ; a variable?
  jr z,.pcv      ; yes
  cp RG_FLIT     ; an f32 literal?
  jr z,.pcf
  cp RG_CONST    ; a constant?
  pop hl         ; the place
  ret nz         ; no
  push hl        ; the place
  xor a          ; record 0
  call rgValA    ; DE = its word
  call rgWtoF    ; DE:HL = its f32

; Its f32 DE:HL stored at the place on
; the stack.

.pcst:
  ex de,hl       ; DE = the low word
  ex (sp),hl     ; the high one kept
  push hl        ; the place
  ld a,$21       ; LD HL,low word
  rst $28
  pop de         ; the place
  push de
  ld a,$22       ; LD (place),HL
  rst $28
  pop hl         ; the place
  inc hl         ; plus 2
  inc hl
  ex (sp),hl     ; HL = the high word
  ex de,hl       ; into DE
  ld a,$21       ; LD HL,high word
  rst $28
  pop de         ; the place plus 2
  ld a,$22       ; LD (place+2),HL
  rst $28
  xor a          ; Z: stored
  ret

; An f32 literal: its bytes from RGPOOL.

.pcf:
  xor a          ; record 0
  call rgValA    ; E = its number
  ld a,e         ; 4 bytes each
  add a,a
  add a,a
  ld hl,RGPOOL   ; its bytes
  call rgIdx
  ld e,(hl)      ; the low word
  inc hl
  ld d,(hl)
  inc hl
  ld a,(hl)      ; the high word
  inc hl
  ld h,(hl)
  ld l,a
  ex de,hl       ; DE:HL
  jr .pcst       ; stored

.pcv:
  call intHooks  ; the conversions
  xor a          ; record 0
  call rgCell    ; DE = its cell
  ld a,$21       ; LD HL,cell
  rst $28
  pop de         ; the place
  ld a,$11       ; LD DE,place
  rst $28
  ld de,I6_TOF   ; CALL I16F32
  call i16Call   ; relocated
  xor a          ; Z: stored
  ret

; Compile V = value with V's kind in
; TARGTYPE, its cell in TARGCELL and
; the value at XPSOURCE, then jump to
; the next statement. Text after the
; value is slice's; a value of the
; other type, TYPE MISMATCH. Main
; registers change.

pLet:
  ld a,(TARGTYPE)   ; 0 f32, 1 integer,
  cp 2           ; 2 string: PCTX 7
  jr nz,.lk
  ld a,7

.lk:
  ld (PCTX),a    ; how it is stored
  call pRec      ; recorded
  call spendSt   ; nothing after it?
  jp nz,synErr    ; more follows
  call pLetS     ; stored
  jp nextStmt    ; done

; Emit V = the value pLetR recorded,
; as pLet, and return with HL kept.
; Main registers change.

pLetS:
  call pTyOk     ; the target's type?
  jp nz,typErr   ; no
  push hl        ; the source cursor
  ld a,(PCTX)    ; a string?
  cp 7
  jr z,.lstr
  or a           ; an integer target?
  jr z,.lint     ; no: an f32 one
  call pFdiv     ; / rounded down?

.lint:
  call pInts     ; integers alone?
  jr nz,.lf32    ; no: f32 code
  ld a,(PCTX)    ; an integer target?
  or a           ; an integer target?
  jr z,.lfw      ; no: an f32 one
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  call nc,rgAdmit   ; the checks
  jr c,.lre      ; not provable
  call rgMark    ; truths in A
  call rgEmit    ; the value in HL
  ld a,$22       ; LD (target),HL
  ld de,(TARGCELL)  ; the target
  rst $28     ; the store
  jr .ldone      ; done

; An integer value for an f32 target,
; a word computed in HL and promoted
; in place.

.lfw:
  call pWord     ; a proven word?
  jr c,.lre      ; no
  ld de,(TARGCELL)  ; the target
  call pConst    ; a constant?
  jr z,.ldone    ; stored
  call rgEmit    ; the value in HL
  ld de,(TARGCELL)  ; the target
  call pToF      ; promoted
  jr .ldone      ; done

.lre:
  call pRec      ; again, unrewritten

.lf32:
  ld a,(PCTX)    ; an f32 target?
  or a
  jr nz,.lfe     ; no
  ld de,(TARGCELL)  ; a literal alone
  call pConst    ; stored?
  jr z,.ldone

.lfe:
  call f32Emit   ; the code
  jr .ldone

; A string: a variable or literal alone
; stored straight to the target, else
; its descriptor from T0 to the target,
; LD HL,T0, LD DE,cell, LD BC,3, LDIR.

.lstr:
  ld a,(RGCOUNT)    ; one record?
  dec a
  jr nz,.lsx     ; no
  rst $10      ; of record 0
  cp RG_SVAR     ; a variable?
  jr z,.lsl
  cp RG_SLIT     ; a literal?
  jr nz,.lsx

.lsl:
  xor a          ; record 0
  ld de,(TARGCELL)  ; to the target
  call fSLeaf    ; stored
  jr .ldone

.lsx:
  call f32Emit   ; the value in T0
  xor a          ; LD HL,T0
  call fTAddr
  call ldHlw
  ld de,(TARGCELL)  ; LD DE,cell
  ld a,$11
  rst $28
  rst $18        ; LD BC,3: LDIR
  DB 5,$01,3,0,$ED,$B0

.ldone:
  pop hl         ; the cursor
  ret

; Compile IF's condition at HL with its
; jump to the false branch, then jump
; on to ifAfter for THEN or GOTO. A
; word in HL is tested by its
; relation's flags or its truth, as
; RGLOGIC.ASM marks it; an f32 in T0 by
; LD A,(T0+3) and OR A for a relation's
; -1 or 0, else by its exponent's bits.
; A string is TYPE MISMATCH, and no
; THEN or GOTO after it SYNTAX. Main
; registers change.

pIf:
  rst $20        ; past spaces
  ld (XPSOURCE),hl  ; its start
  push hl        ; kept
  ld a,2         ; a condition
  ld (PCTX),a
  call pRec      ; recorded
  call pTyOk     ; a number?
  jp nz,typErr   ; no
  rst $20        ; the next byte
  ld b,a
  ld a,(BlkMode)
  cp 3
  ld a,b
  jr c,.oldIf
  or a
  jp nz,synErr
  jr .ifk
.oldIf:
  cp $A7         ; THEN?
  jr z,.ifk
  cp $89         ; or GOTO?
  jp nz,synErr   ; else SYNTAX

.ifk:
  push hl        ; after it
  call pInts     ; integers alone?
  jr nz,.iff     ; no: f32 code
  ld a,1         ; a condition: its
  ld (RGCOND),a  ; root jumps
  call rgRewr    ; keyhole rewrites
  call rgAnal    ; the descriptors
  jr c,.ifr      ; not provable
  ld a,(RGCOUNT)    ; the count
  dec a          ; the condition
  call rgFits    ; a word?
  call nc,rgAdmit   ; the checks
  jr c,.ifr      ; not provable
  call rgMark    ; truths and jumps
  call pFalse    ; RGF, the false one
  call rgEmit    ; the condition
  xor a          ; zero
  ld (RGCOND),a  ; done
  jr .ifdone     ; on to ifAfter

.ifr:
  xor a          ; zero
  ld (RGCOND),a  ; done
  call pRec      ; again, unrewritten

.iff:
  call f32Emit   ; the value in T0
  call pFalse    ; RGF, the false one
  ld a,(RGCOUNT)    ; the last record
  dec a
  rst $10      ; its operation
  cp RG_REL      ; a relation's -1/0?
  jr z,.ifrl
  cp RG_SREL     ; or a string one's?

.ifrl:
  push af        ; Z if so
  xor a          ; T0
  call fTAddr    ; DE = T0
  inc de         ; its sign and
  inc de         ; exponent bytes
  inc de         ; byte 3
  ld a,$3A       ; LD A,(T0+3)
  rst $28
  pop af         ; a relation?
  jr nz,.ifx     ; no
  ld a,$B7       ; OR A
  rst $08
  jr .ifj

; AND 7Fh, LD B,A, LD A,(T0+2), AND 80h,
; OR B: zero when the exponent is, as
; tryIf tests.

.ifx:
  rst $18        ; AND 7Fh: LD B,A
  DB 3,$E6,$7F,$47
  dec de         ; byte 2
  ld a,$3A       ; LD A,(T0+2)
  rst $28
  rst $18        ; AND 80h: OR B
  DB 3,$E6,$80,$B0

.ifj:
  ld a,$CA       ; JP Z,false
  ld de,(RGF)
  rst $28

.ifdone:
  pop hl         ; after it
  pop af         ; drop the start
  ld a,(BlkMode)
  cp 3
  jp nc,doDone
  jp ifAfter     ; THEN or GOTO

; RGF = the IF's false branch, as
; ifJump finds it, with the condition's
; end two levels up the stack. Main
; registers change.

pFalse:
  pop bc         ; our return
  pop hl         ; after it
  push hl        ; kept
  push bc        ; back
  ld a,(BlkMode)
  cp 3
  jp nc,doFalse
  call blkTest
  jr z,pTarget
  call elMatch   ; an ELSE of its own?
  call z,elPush  ; DE = its code
  call nz,nextLine
pTarget:
  ld (RGF),de    ; the false branch
  ret

%include "PRINT.ASM"
