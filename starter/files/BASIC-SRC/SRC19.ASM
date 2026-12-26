.eecl:
  ld a,(RGI)     ; this step
  call rgValA    ; DE = its cell
  ld a,$21       ; LD HL,cell
  call emitW     ; emitted
  ld hl,(NOUTARR)   ; the array module
  ld de,AR_ONE   ; its entry
  call callRel   ; CALL AR_ONE
  rst $18        ; the element's value
  DB 4,$7E,$23,$66,$6F
  ret

; Emit element step RGI of two
; subscripts: the first in HL, the
; second in DE, as rgDeR leaves them,
; then LD B,D, LD C,E, EX DE,HL, LD
; HL,cell and CALL AR_TWO, which checks
; them and returns the element's
; address. Then its value, LD A,(HL),
; INC HL, LD H,(HL), LD L,A, unless the
; step is the root and RGADR is set,
; when the address is the value: an
; assignment's target. Main registers
; change.

rgEmE2:
  ld c,1         ; EX after POP
  call rgDeR     ; HL first, DE second
  rst $18        ; BC = the second,
  DB 3,$42,$4B,$EB  ; DE = the first
  ld a,(RGI)     ; this step
  call rgValA    ; DE = its cell
  ld a,$21       ; LD HL,cell
  call emitW     ; emitted
  ld hl,(NOUTARR)   ; the array module
  ld de,AR_TWO   ; its entry
  call callRel   ; CALL AR_TWO
  ld a,(RGADR)   ; a target's address?
  or a
  jr z,.e2val    ; no: its value
  ld a,(RGCOUNT)    ; the root?
  dec a
  ld hl,RGI
  cp (hl)
  ret z          ; the address

.e2val:
  rst $18        ; the element's value
  DB 4,$7E,$23,$66,$6F
  ret

; The right operand of step RGI into
; DE: LD DE,(cell) for a load, LD DE,n
; for a literal, else POP DE, and EX
; DE,HL when C is not zero. Main
; registers change.

rgDeR:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgOp      ; its operation
  cp RG_LOAD     ; a load?
  jr z,.dldl
  cp RG_CONST    ; a literal?
  jr z,.dldc
  ld a,$D1       ; POP DE
  rst $08
  ld a,c         ; EX DE,HL too?
  or a
  ret z          ; no
  ld a,$EB       ; EX DE,HL
  rst $08
  ret

.dldl:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgCell    ; DE = its cell
  ld a,$ED       ; the prefix
  rst $08
  ld a,$5B       ; LD DE,(cell)
  jp emitW

.dldc:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgValA    ; DE = it
  ld a,$11       ; LD DE,n
  jp emitW

; \, MOD or / of step RGI by the
; runtime's routine at offset DE: the
; right one into DE, then LD A,D, OR E
; and JP Z to the DIVISION BY ZERO hook
; unless it is a literal, then CALL the
; routine, which traps a quotient of
; 32768 itself. Main registers change.

rgEmRt:
  push de        ; the routine
  call intHooks  ; the conversions
  ld c,1         ; EX after POP
  call rgDeR     ; DE = the divisor
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgOp      ; its operation
  cp RG_CONST    ; a literal?
  jr z,.rtc      ; no zero test
  ld a,1         ; brings the hook
  ld (MODIDIV),a
  rst $18        ; LD A,D: OR E
  DB 2,$7A,$B3
  ld a,$CA       ; JP Z,hook
  ld de,(NOUTDIV)   ; the hook
  call emitW     ; emitted

.rtc:
  pop de         ; the routine
  jp i16Call     ; CALL it

; MOD of step RGI: by 2^k inline, by
; anything else I16MOD. MOD 1 is LD
; HL,0. A dividend never negative takes
; the bits under 2^k, LD A,L, AND m and
; LD L,A then LD H,0, or LD A,H, AND m
; and LD H,A. Else the result keeps the
; dividend's sign: when it is negative
; and the bits under 2^k are not zero,
; the bits above are set. Main
; registers change.

rgEmMod:
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  call rgOp      ; its operation
  cp RG_CONST    ; a literal?
  jr nz,.mprt    ; no
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  call rgValA    ; DE = it
  call rgLog2    ; a power of two?
  jr nc,.mpw     ; yes

.mprt:
  ld de,I6_MOD   ; I16MOD
  jp rgEmRt

.mpw:
  dec de         ; the mask
  ld a,d         ; zero?
  or e
  jr nz,.mpm     ; no
  ld a,$21       ; MOD 1: LD HL,0
  jp emitW

.mpm:
  ld a,(RGI)     ; this step
  sub 2          ; the dividend
  call rgFct     ; its descriptor
  bit 6,(hl)     ; may be negative?
  jr nz,.mps     ; yes
  ld a,d         ; past a byte?
  or a
  jr nz,.mpuh    ; yes
  ld a,e         ; 8 bits?
  inc a
  jr z,.mpu8     ; L as it is
  call .mpand    ; LD A,L: AND m
  ld a,$6F       ; LD L,A
  rst $08

.mpu8:
  rst $18        ; LD H,0
  DB 2,$26,0
  ret

.mpuh:
  ld a,$7C       ; LD A,H
  rst $08
  ld a,$E6       ; AND m high
  rst $08
  ld a,d
  rst $08
  ld a,$67       ; LD H,A
  rst $08
  ret

; LD A,L, AND m, with E the mask.

.mpand:
  ld a,$7D       ; LD A,L
  rst $08
  ld a,$E6       ; AND m
  rst $08
  ld a,e
  rst $08
  ret

.mps:
  ld a,d         ; past a byte?
  or a
  jr nz,.mpsh    ; yes
  ld a,e         ; 8 bits?
  inc a
  jr z,.mps8
  call .mpand    ; LD A,L: AND m
  rst $18        ; LD L,A: BIT 7,H
  DB 9,$6F,$CB,$7C,$26,0,$28,7,$B7,$28
  rst $18        ; JR Z: OR not m
  DB 2,4,$F6
  ld a,e         ; not m
  cpl
  rst $08
  rst $18        ; LD L,A: DEC H
  DB 2,$6F,$25
  ret

; MOD 256: BIT 7,H, LD H,0, JR Z, LD
; A,L, OR A, JR Z, DEC H.

.mps8:
  rst $18
  DB 10,$CB,$7C,$26,0,$28,5,$7D,$B7
  DB $28,1
  ld a,$25       ; DEC H
  rst $08
  ret

; Past a byte: LD A,H, AND m, BIT 7,H,
; LD H,A, JR Z, OR L, JR Z, LD A,H, OR
; not m, LD H,A.

.mpsh:
  ld a,$7C       ; LD A,H
  rst $08
  ld a,$E6       ; AND m high
  rst $08
  ld a,d
  rst $08
  rst $18        ; BIT 7,H: LD H,A
  DB 9,$CB,$7C,$67,$28,7,$B5,$28,4,$7C
  ld a,$F6       ; OR not m high
  rst $08
  ld a,d
  cpl
  rst $08
  ld a,$67       ; LD H,A
  rst $08
  ret

; A = the marks of step RGI, its
; descriptor's high byte. HL changes.

rgMrk:
  ld a,(RGI)     ; this step
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  ld a,(hl)      ; its marks
  ret

; A = the byte at HL + A. HL changes.

rgIdxA:
  call rgIdx     ; HL += A
  ld a,(hl)      ; its byte
  ret

; After step RGI, for truths and jumps.
; In jump mode, a relation has jumped
; and an AND passing it on does
; nothing; a truth in A is tested, OR
; A unless AND, OR or XOR has set Z,
; and any other value is tested as a
; word, LD A,H and OR L, or for a truth
; LD A,L and OR A; then JP Z to the
; false branch. A truth in A whose
; parent does not take one becomes a
; word, LD L,A and LD H,A. A value
; whose parent takes a truth in A, but
; a literal or load it takes itself,
; goes to A, LD A,L. Main registers
; change.

rgPostL:
  ld a,(RGI)     ; this step
  call rgOp      ; its operation
  cp RG_NEG      ; a leaf?
  jr nc,.plop    ; no
  ld a,(RGI)     ; this step
  inc a          ; the next
  call rgOp      ; its operation
  cp RG_ADD      ; a binary step's
  ret nc         ; right one: nothing

.plop:
  call rgMrk     ; its marks
  ld c,a         ; kept
  bit 2,c        ; jump mode?
  jr z,.plnj     ; no
  ld a,(RGI)     ; this step
  call rgOp      ; its operation
  cp RG_REL      ; jumped already
  ret z
  ld b,a         ; the operation
  bit 3,c        ; a truth in A?
  jr z,.plw      ; no
  sub RG_AND     ; AND, OR or XOR
  cp 3           ; set Z?
  jr c,.pljz     ; yes
  ld a,$B7       ; OR A
  rst $08
  jr .pljz

.plw:
  ld a,b         ; the operation
  cp RG_AND      ; an AND
  jr nz,.plw2
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgStA     ; its start
  dec a          ; the left
  call rgFct     ; its descriptor
  inc hl         ; the high byte
  bit 2,(hl)     ; passing jumps on?
  ret nz         ; then nothing

.plw2:
  ld a,(RGI)     ; this step
  call rgFct     ; its descriptor
  ld a,(hl)      ; its low byte
  and $7F        ; a truth?
  cp $41
  jr nz,.plhl    ; no
  rst $18        ; LD A,L: OR A
  DB 2,$7D,$B7
  jr .pljz

.plhl:
  rst $18        ; LD A,H: OR L
  DB 2,$7C,$B5

.pljz:
  ld a,$CA       ; JP Z
  ld de,(RGF)    ; the false branch
  jp emitW

.plnj:
  ld a,(RGCOUNT)    ; the count
  dec a          ; the last step?
  ld hl,RGI
  cp (hl)
  ld b,0         ; no parent takes A
  jr z,.plpa     ; the root
  ld a,(hl)      ; this step
  push bc        ; C = its marks
  call rgTakA    ; its parent takes A?
  pop bc
  jr z,.plpa     ; no
  inc b          ; yes

.plpa:
  bit 3,c        ; a truth in A?
  jr z,.plv      ; no
  inc b          ; the parent
  dec b          ; takes it?
  ret nz         ; yes
  rst $18        ; LD L,A: LD H,A
  DB 2,$6F,$67
  ret

.plv:
  inc b          ; the parent
  dec b          ; takes A?
  ret z          ; no
  ld a,$7D       ; LD A,L
  rst $08
  ret
