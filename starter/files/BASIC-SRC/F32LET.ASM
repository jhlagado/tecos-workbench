; f32 code without slots, for PIPE.ASM:
; calls of the binary and unary
; helpers on the values themselves, a
; right operand by its address, a left
; one copied first to a temporary,
; temporary k slot k's payload, NOUTEVL
; + 5k + 1. No slot is tagged and
; evalTop does not move, so the string
; collector never sees them. The
; helpers load and check each operand.
; X = X op b works on X in place.

; F32MD is PCTX, how the value is used:
; 0 stored in an f32, 1 in an integer,
; 2 tested by IF, 3 left for fXpr, 4
; printed, 5 an element's address for
; an assignment, pushed, 6 DIM, 7
; stored in a string, 8 a word argument
; and 9 a byte one.

F32MD     EQU   PCTX

; RGSTART is the compile-time stack: a
; record's number, or 80h plus a
; temporary's.

; Emit the records, ending as F32MD
; says. A value alone is put in T0, an
; f32 variable through the loader,
; which checks it as the expression
; path does, or for an f32 target
; stored there straight from the
; loader. Main registers change.

f32Emit:
  xor a          ; from record 0,
  ld (RGI),a     ; an empty stack
  ld (RGPOS),a
  ld (PSMADE),a  ; no string made yet
  ld a,(RGCOUNT)    ; an operation?
  dec a
  jr nz,.fops    ; yes
  ld a,4         ; the arena
  call xpSelect
  xor a          ; record 0
  rst $10      ; its operation
  cp RG_SKEY     ; INKEY$, ERR and ERL
  jr z,.fops     ; are made as steps
  cp RG_SFN
  jr z,.fops
  cp RG_FVAR     ; an f32 variable?
  jr z,.fvl
  ld c,0         ; else into T0
  xor a          ; record 0
  call fMat
  jp .fend       ; then as F32MD says

; LD HL,cell, CALL the loader, then LD
; (T0),HL and LD (T0+2),DE, or the
; target's cells.

.fvl:
  xor a          ; record 0
  call rgCell    ; DE = its cell
  ld a,$21       ; LD HL,cell
  rst $28
  ld a,$CD       ; CALL the loader
  ld de,(NOUTLOAD)
  rst $28
  ld de,(TARGCELL)  ; the target
  ld a,(F32MD)   ; an f32 target?
  or a
  jr z,.fvs      ; straight there
  xor a          ; T0
  call fTAddr    ; DE = T0

.fvs:
  push de
  ld a,$22       ; LD (place),HL
  rst $28
  pop de
  inc de         ; place + 2
  inc de
  ld a,$ED       ; LD (place+2),DE
  rst $08
  ld a,$53
  rst $28
  ld a,(F32MD)   ; an f32 target?
  or a
  ret z          ; stored
  jp .fend       ; else as F32MD says

.fops:
  ld a,4         ; the arena
  call xpSelect
  call fMarks    ; subscripts' ends

.felp:
  ld a,(RGCOUNT)    ; the count
  ld hl,RGI      ; the record
  cp (hl)        ; all done?
  jp z,.fend     ; then the store
  ld a,(hl)      ; this record
  rst $10      ; its operation
  cp RG_NEG      ; negation?
  jr z,.fneg
  cp RG_NOT      ; NOT?
  jr z,.fnot
  cp RG_FFUN     ; a function?
  jr z,.ffun
  cp RG_FVAR     ; an f32 variable
  jr z,.fleaf    ; or a literal is
  cp RG_FLIT     ; a value
  jr z,.fleaf
  cp RG_REG      ; and so is REG's
  jr z,.fleaf
  cp RG_SVAR     ; a string step?
  jr c,.fnst
  cp RG_FN+1
  jr nc,.fnst
  call fStr      ; STREMIT.ASM's
  jp .fenx

.fnst:
  cp RG_ELEM     ; an element?
  jp z,.felem
  cp RG_ELG
  jp nc,.felem
  cp RG_ADD      ; an integer?
  jp nc,.fbin    ; no: an operation

.fleaf:
  ld a,(RGI)     ; its number
  call fPush     ; on the stack
  jp .fenx

; Negation: the operand in temporary k,
; then LD HL,Tk, LD A,0, CALL the unary
; helper.

.fneg:
  ld a,2         ; the unary helper
  call xpSelect
  call fPop      ; A = the operand
  call fLeft     ; into Tk, A = k
  push af        ; k
  call fLdHl     ; LD HL,Tk
  rst $18        ; LD A,0: minus
  DB 2,$3E,0
  ld a,$CD       ; CALL the helper
  ld de,(NOUTUNA)
  rst $28     ; emitted
  pop af         ; k
  or $80         ; a temporary
  call fPush     ; is the result
  jp .fenx

; NOT: LD HL,Tk, LD A,0 and CALL the
; logic helper.

.fnot:
  ld a,32+8      ; logic and floor
  call xpSelect
  call fPop      ; A = the operand
  call fLeft     ; into Tk, A = k
  push af        ; k
  call fLdHl     ; LD HL,Tk
  rst $18        ; LD A,0: NOT
  DB 2,$3E,0
  ld a,$CD       ; CALL the helper
  ld de,(NOUTLOG)
  rst $28     ; emitted
  pop af         ; k
  or $80         ; a temporary
  call fPush     ; is the result
  jp .fenx

; A function: the operand in Tk, then
; fFun's call on it.

.ffun:
  call fPop      ; A = the operand
  call fLeft     ; into Tk, A = k
  push af        ; k
  call fLdHl     ; LD HL,Tk
  ld a,(RGI)     ; this record
  call rgValA    ; E = the token
  call fFun      ; the call
  pop af         ; k
  or $80         ; a temporary
  call fPush     ; is the result
  jp .fenx

; An element: its n subscripts the top
; n entries, at places p to p + n - 1,
; each already a word in its place's
; temporary, as fSubX left it; then
; AR_ADR with HL the array's cell, DE
; Tp, B n and C the element's size, and
; the value at the address it returns
; into Tp: an integer's by I16F32, an
; f32's by LDIR.

.felem:
  call fElArgs   ; B = n, C = size
  ld a,(RGPOS)   ; the top
  sub b          ; less n: p
  ld (RGPOS),a   ; the element's place
  push bc        ; n and size
  ld a,(RGI)     ; this record
  call rgValA    ; DE = the cell
  ld a,$21       ; LD HL,cell
  rst $28
  ld a,(RGPOS)   ; Tp
  call fTAddr    ; DE = Tp
  ld a,$11       ; LD DE,Tp
  rst $28
  pop bc         ; n and size
  push bc
  ld a,$01       ; LD BC,n:size
  rst $08
  ld a,c         ; the size
  rst $08
  ld a,b         ; the count
  rst $08
  call fElRoot   ; a target's address?
  ld de,AR_DIM   ; DIM's
  jr z,.fedim    ; DIM
  ld de,AR_ADR   ; else AR_ADR's
  jr nc,.fead    ; a value

; F32MD 5: the root's address is pushed
; for the assignment, PUSH HL.

  call fArCall   ; CALL AR_ADR
  pop bc         ; drop n and size
  ld a,(RGCOUNT)    ; the root?
  dec a
  ld hl,RGI
  cp (hl)
  jr nz,.fevp    ; no: VARPTR's
  ld a,$E5       ; PUSH HL
  rst $08
  jp fEnd        ; the slot top reset

; VARPTR's argument: the address, LD
; (Tp+2),HL, as VARPTR takes it.

.fevp:
  ld a,(RGPOS)   ; Tp + 2
  call fTAddr
  inc de
  inc de
  ld a,$22       ; LD (Tp+2),HL
  rst $28
  ld a,(RGPOS)   ; a number's place
  or $80
  call fPush
  jp .fenx       ; and on

.fedim:
  call fArCall   ; CALL AR_DIM
  pop bc         ; drop n and size
  jp fEnd        ; the slot top reset

.fead:
  call fArCall   ; CALL AR_ADR
  ld a,(RGPOS)   ; Tp
  call fTAddr    ; DE = Tp
  ld a,$11       ; LD DE,Tp
  rst $28
  pop bc         ; the size
  ld a,c
  cp 3           ; a string's?
  jr z,.fes      ; LDIR
  cp 4           ; an f32's?
  jr z,.fef      ; LDIR
  call intHooks  ; the conversions
  ld de,I6_TOF   ; CALL I16F32
  call i16Call
  jr .fepu

.fes:
  rst $18        ; LD BC,3: LDIR
  DB 5,$01,3,0,$ED,$B0
  call fsPush    ; a string at p
  jp .fenx

.fef:
  rst $18        ; LD BC,4: LDIR
  DB 5,$01,4,0,$ED,$B0

.fepu:
  ld a,(RGPOS)   ; Tp
  or $80         ; a temporary
  call fPush     ; is the result
  jp .fenx

; + - * / ^: the right one's address
; in DE, the left one in Tk or, for the
; last step of X = X op b but ^, X
; itself, since F32BIN leaves X as it
; was when it traps; then LD A,n, n 0
; to 3, and CALL the binary helper, or
; CALL MF_POW for ^.

.fbin:
  call fPop      ; the right
  push af        ; kept
  call fPop      ; the left
  ld b,a         ; kept
  ld a,(RGCOUNT)    ; the last step?
  dec a
  ld hl,RGI
  cp (hl)
  jr nz,.fbt     ; no
  ld a,(F32MD)   ; an f32 target?
  or a
  jr nz,.fbt     ; no
  ld a,(hl)      ; this record
  push bc        ; the left
  rst $10      ; its operation
  pop bc
  cp RG_FDIV     ; /, or + - *, which
  jr z,.fbs      ; F32BIN does
  cp RG_ADD
  jr c,.fbt
  cp RG_MUL+1
  jr nc,.fbt

.fbs:
  ld a,b         ; the left
  call fSelf     ; X itself?
  jr nz,.fbt     ; no
  pop af         ; the right
  ld b,0         ; in T0 if need be
  call fAddr     ; DE = its address
  push de        ; kept
  ld de,(TARGCELL)  ; LD HL,X
  ld a,$21
  rst $28
  pop de         ; the right's
  call fOper     ; LD DE: LD A: CALL
  ld a,1         ; stored already
  ld (RGPOS),a   ; X = X op b is done
  ld a,$FF       ; mark it
  ld (RGSTART),a
  jr .fenx

.fbt:
  ld a,b         ; the left
  call fLeft     ; into Tk, A = k
  ld c,a         ; k
  pop af         ; the right
  push bc        ; k
  ld b,c         ; k
  inc b          ; its place, k + 1
  call fAddr     ; DE = its address
  pop bc         ; k
  push bc
  push de        ; kept
  ld a,c         ; k
  call fLdHl     ; LD HL,Tk
  pop de         ; the right's
  call fOper     ; LD DE: LD A: CALL
  pop bc         ; k
  ld a,c         ; the result
  or $80         ; a temporary
  call fPush     ; in Tk

.fenx:
  ld a,(RGI)     ; this record
  ld hl,RGPAR    ; its mark
  call rgIdx
  ld a,(hl)      ; a subscript's end?
  or a
  call nz,fSubX  ; floored now
  ld hl,RGI      ; the record
  inc (hl)       ; the next
  jp .felp       ; and on

; The value is T0, copied to V: LD
; HL,(T0), LD (V),HL, LD HL,(T0+2), LD
; (V+2),HL. X = X op b stored it.

.fend:
  call fEnd      ; the slot top reset
  ld a,(F32MD)   ; a condition, or a
  cp 2           ; value for fXpr?
  ret nc         ; T0 has it
  dec a          ; an integer target?
  jr z,.fint
  ld a,(RGSTART)    ; done in place?
  cp $FF
  ret z
  xor a          ; T0
  call fTAddr
  ld hl,(TARGCELL)  ; V
  jp fCopy       ; T0 to V

; An integer target: LD HL,T0, LD DE,V
; and CALL F32I16, which floors it and
; traps a value outside a word.

.fint:
  call selCv     ; the conversions
  xor a          ; T0
  call fTAddr
  ld a,$21       ; LD HL,T0
  rst $28
  ld de,(TARGCELL)  ; V
  ld a,$11       ; LD DE,V
  rst $28
  ld de,I6_TOI   ; CALL F32I16
  jp i16Call

; RST 5, the slot top back at the
; arena's base, when the value made a
; string, so the collector never sees a
; slot the code reuses. A changes.

fEnd:
  ld a,(PSMADE)  ; a string made?
  or a
  ret z          ; no
  jp xpEmpty     ; RST 5

%include "LETSTACK.ASM"
