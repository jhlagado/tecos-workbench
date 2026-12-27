; Range analysis, continued: relations,
; NOT, AND, OR and XOR, and an IF's
; condition. A truth value, -1 or 0,
; lives in A as FFh or 00h while
; relations and logic combine it: PUSH
; AF and POP DE bring the left one to
; D. A condition jumps to the IF's
; false branch: its relation on the
; flags, an AND of two truths one test
; at a time. Descriptor bit 11 marks a
; step whose truth is in A, and bit 10
; one in the condition's jump mode.

; Fill RGPAR with each step's parent,
; from a stack of steps on the CPU
; stack, which RGT saves. Main
; registers change.

rgParent:
  ld (RGT),sp    ; the stack
  ld c,0         ; the step

.prlp:
  ld a,(RGCOUNT)    ; the count
  cp c           ; all done?
  jr z,.prx      ; done
  ld a,c         ; this step
  rst $10      ; its operation
  cp RG_NEG      ; a value?
  jr c,.prv      ; yes
  cp RG_ADD      ; unary?
  jr c,.pru      ; one operand
  cp RG_ELEM     ; an element?
  jr z,.pru      ; one operand
  pop de         ; E = the right
  call .prset    ; its parent

.pru:
  pop de         ; the operand
  call .prset    ; its parent

.prv:
  push bc        ; C on the stack
  inc c          ; the next
  jr .prlp       ; and on

.prx:
  ld sp,(RGT)    ; the stack back
  ret

.prset:
  ld a,e         ; the operand
  ld hl,RGPAR    ; its parent's
  call rgIdx     ; place
  ld (hl),c      ; this step
  ret

; NZ when step A's parent takes it as
; a truth in A: bit 11, but not a
; relation, whose operands are words.
; BC and DE survive; A and HL change.

rgTakA:
  ld hl,RGPAR    ; the parents
  call rgIdx     ; step A's
  ld a,(hl)      ; its parent
  push af        ; kept
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  bit 3,(hl)     ; a truth in A?
  jr z,.tkx      ; no: Z
  pop af         ; the parent
  rst $10      ; its operation
  cp RG_REL      ; Z for a relation
  jr z,.tkz
  or a           ; else NZ
  ret

.tkx:
  pop af         ; drop it
  cp a           ; Z
  ret

.tkz:
  cp a           ; Z
  ret

; Mark the truths in A and the jumps.
; A relation, NOT, AND, OR or XOR whose
; value is -1 to 0 has bit 11. An IF's
; condition is in jump mode, bit 10,
; and an AND in jump mode passes it to
; two such operands when the right one
; has no check that a jump could skip;
; that AND emits nothing. A relation in
; jump mode jumps instead. Neither
; keeps bit 11. Main registers change.

rgMark:
  ld c,0         ; the step

.mklp:
  ld a,(RGCOUNT)    ; the count
  cp c           ; all done?
  jr z,.mkj      ; then the jumps
  ld a,c         ; this step
  call rgTop     ; a truth operation?
  jr nz,.mknx    ; no
  ld a,c         ; this step
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  set 3,(hl)     ; truth in A

.mknx:
  inc c          ; the next
  jr .mklp       ; and on

.mkj:
  ld a,(RGCOND)  ; a condition?
  or a           ; else no jumps
  ret z
  dec c          ; the condition
  ld a,c         ; its step
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  set 2,(hl)     ; jump mode
  inc c          ; from the top

.mkdn:
  dec c          ; the step below
  ld a,c         ; this step
  cp $FF         ; all done?
  ret z          ; done
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  bit 2,(hl)     ; jump mode?
  jr z,.mkdn     ; no
  ld a,c         ; this step
  rst $10      ; its operation
  cp RG_REL      ; a relation?
  jr z,.mkrel    ; jumps itself
  cp RG_AND      ; AND?
  jr nz,.mkdn    ; no
  ld a,c         ; this step
  dec a          ; the right
  call rgTop     ; a truth operation?
  jr nz,.mkdn    ; no
  ld a,c         ; this step
  dec a          ; the right
  call rgStA     ; its start
  ld b,a         ; kept
  dec a          ; the left
  call rgTop     ; a truth operation?
  jr nz,.mkdn    ; no
  call .mkchk    ; a check on the right?
  jr nz,.mkdn    ; then no
  ld a,b         ; the right's start
  dec a          ; the left
  call .mkjs     ; jump mode
  ld a,c         ; this step
  dec a          ; the right
  call .mkjs     ; jump mode

.mkrel:
  ld a,c         ; this step
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  res 3,(hl)     ; no truth in A
  jr .mkdn       ; and on

.mkjs:
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  set 2,(hl)     ; jump mode
  ret

; NZ when a step from B to C - 1, the
; right operand, can fail: it checks
; for ILLEGAL QUANTITY, bit 15 or bit
; 12, or it is an element, whose
; subscript AR_ONE checks. B and C
; survive.

.mkchk:
  ld a,b         ; its first step

.mkcl:
  cp c           ; past it?
  jr z,.mkc0     ; none checks
  push af        ; kept
  rst $10      ; its operation
  cp RG_ELEM     ; an element?
  jr z,.mkel     ; yes
  cp RG_E2       ; of two?
  jr nz,.mknf    ; no

.mkel:
  pop de         ; drop the step
  or a           ; NZ: it can fail
  ret

.mknf:
  pop af         ; the step
  push af        ; kept
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  ld a,(hl)      ; its marks
  and $90        ; checked?
  pop de         ; D = the step
  ret nz         ; checked
  ld a,d         ; the step
  inc a          ; the next
  jr .mkcl

.mkc0:
  xor a          ; Z: none
  ret

; Carry when step A is a relation of a
; value that may not fit a word. Main
; registers change.

rgRelW:
  ld c,a         ; the step
  rst $10      ; its operation
  cp RG_REL      ; a relation?
  jr z,.rwr      ; yes
  or a           ; no carry
  ret

.rwr:
  ld a,c         ; the step
  dec a          ; the right
  push af        ; kept
  call rgFits    ; may it not fit?
  pop bc         ; B = the right
  ret c          ; then refused
  ld a,b         ; the right
  call rgStA     ; its start
  dec a          ; the left
  jp rgFits      ; carry if not

; Z when step A is a relation, NOT,
; AND, OR or XOR whose value is -1 to
; 0. BC and DE survive; A and HL
; change.

rgTop:
  push af        ; the step
  rst $10      ; its operation
  cp RG_NOT      ; NOT?
  jr z,.tpt      ; a truth operation
  cp RG_REL      ; REL to XOR?
  jr c,.tpn      ; below
  cp RG_XOR+1    ; past XOR?
  jr nc,.tpn     ; above

.tpt:
  pop af         ; the step
  call rgFct     ; its descriptor
  ld a,(hl)      ; its low byte
  and $7F        ; width and sign
  cp $41         ; one signed bit?
  ret            ; Z: -1 to 0

.tpn:
  pop af         ; drop it
  or 1           ; NZ
  ret

; Nothing when the value before step
; RGI is in jump mode, which leaves no
; value; PUSH AF when it is a truth in
; A for its parent; else PUSH HL, and
; PUSH BC for a wide one. Main
; registers change.

rgPush:
  ld a,(RGI)     ; this step
  dec a          ; the value before

; The same for the value at step A.

rgPushA:
  push af        ; the step
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  bit 2,(hl)     ; jump mode?
  pop bc         ; B = the step
  ret nz         ; then it left nothing
  push bc        ; the step
  ld a,b         ; the step
  call rgTakA    ; its parent takes A?
  pop bc         ; B = the step
  ld a,$F5       ; PUSH AF
  jr nz,.pha     ; yes
  ld a,$E5       ; PUSH HL
  push bc        ; the step
  rst $08        ; emitted
  pop af         ; A = the step
  jp rgPushC     ; and BC if wide

.pha:
  rst $08        ; PUSH AF
  ret

; Emit relation, NOT, AND, OR, XOR, an
; element, MOD or / rounded down, step
; RGI, operation A. Main registers
; change.

rgEmLg:
  cp RG_ELEM     ; an element?
  jp z,rgEmEl
  cp RG_E2       ; of two?
  jp z,rgEmE2
  cp RG_MOD      ; MOD?
  jp z,rgEmMod
  cp RG_IFDV     ; / rounded down?
  ld de,I6_DIV   ; I16DIV
  jp z,rgEmRt
  cp RG_REL      ; a relation?
  jp z,.elrel
  cp RG_NOT      ; NOT?
  jr nz,.ellog
  call rgMrk     ; its marks
  bit 3,a        ; a truth in A?
  ld a,$2F       ; CPL
  jr nz,.elnt1   ; just CPL
  rst $18        ; a word's bits
  DB 6,$7C,$2F,$67,$7D,$2F,$6F
  ret

.elnt1:
  rst $08        ; CPL
  ret

; AND, OR or XOR: nothing in jump mode
; with its left in jump mode. A truth
; in A takes the right one in A: a
; literal as LD A,FFh or XOR A, a load
; as LD HL,(cell) and LD A,L between
; PUSH AF and POP DE, a computed one
; with POP DE; then AND D, OR D or XOR
; D. A word goes byte by byte.

.ellog:
  sub RG_AND     ; 0 AND, 1 OR, 2 XOR
  ld (RGOPER),a  ; kept
  call rgMrk     ; its marks
  bit 3,a        ; a truth in A?
  jr nz,.ela     ; yes
  bit 2,a        ; jump mode?
  jr z,.elw      ; no
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgStA     ; its start
  dec a          ; the left
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  bit 2,(hl)     ; the left jumps?
  ret nz         ; then nothing here

; Byte by byte: LD A,H, op, LD H,A, LD
; A,L, op, LD L,A, with an immediate
; for a literal, else with D and E.

.elw:
  call .elrt     ; the right's operation
  cp RG_CONST    ; a literal?
  jr nz,.elw2    ; no
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgValA    ; DE = it
  ld hl,LgImm    ; the immediates
  call .elop     ; A = this one's
  ld b,a         ; kept
  ld a,$7C       ; LD A,H
  rst $08
  ld a,b         ; op n
  rst $08
  ld a,d         ; the high byte
  rst $08
  rst $18        ; LD H,A: LD A,L
  DB 2,$67,$7D
  ld a,b         ; op n
  rst $08
  ld a,e         ; the low byte
  rst $08
  ld a,$6F       ; LD L,A
  rst $08
  ret

.elw2:
  call .elde     ; DE = the right
  ld a,$7C       ; LD A,H
  rst $08
  ld hl,LgD      ; op D
  call .elop     ; A = this one's
  rst $08
  rst $18        ; LD H,A: LD A,L
  DB 2,$67,$7D
  ld hl,LgE      ; op E
  call .elop     ; A = this one's
  rst $08
  ld a,$6F       ; LD L,A
  rst $08
  ret

.ela:
  call .elrt     ; the right's operation
  cp RG_CONST    ; a literal?
  jr z,.elac     ; yes
  cp RG_LOAD     ; a load?
  jr z,.elal     ; yes
  ld a,$D1       ; POP DE
  rst $08
  jr .elad       ; then op D

.elac:
  ld a,$F5       ; PUSH AF
  rst $08
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgValA    ; DE = it
  ld a,d         ; zero?
  or e
  ld a,175       ; XOR A, AFh
  jr z,.elac1    ; zero
  rst $18        ; LD A,FFh
  DB 2,$3E,$FF
  jr .elpd       ; then POP DE

.elac1:
  rst $08        ; XOR A
  jr .elpd       ; then POP DE

.elal:
  ld a,$F5       ; PUSH AF
  rst $08
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgCell    ; DE = its cell
  ld a,$2A       ; LD HL,(cell)
  rst $28     ; emitted
  ld a,$7D       ; LD A,L
  rst $08

.elpd:
  ld a,$D1       ; POP DE
  rst $08

.elad:
  ld hl,LgD      ; op D
  call .elop     ; A = this one's
  rst $08
  ret

; A = the right operand's operation.

.elrt:
  ld a,(RGI)     ; this step
  dec a          ; the right
  jp rgOp        ; its operation

; A = byte RGOPER of the table at HL.

.elop:
  ld a,(RGOPER)  ; 0, 1 or 2
  jp rgIdxA      ; its byte

; The right operand into DE: LD
; DE,(cell) for a load, LD DE,n for a
; literal, else POP DE, and EX DE,HL
; when A is not zero. Main registers
; change.

.elde:
  ld c,0         ; no EX DE,HL

.elde2:
  jp rgDeR       ; the right into DE

%include "RGREL.ASM"
