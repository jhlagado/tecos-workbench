; Range analysis, continued from
; RANGE.ASM: the descriptors, from
; 32-bit bounds.

; Give each record its descriptor, in
; RGFACT, from its operands' ranges.
; Carry when a step is not provable:
; a product or quotient by a value,
; a divisor not a power of two, or a
; range past 24 bits. Main registers
; change.

rgAnal:
  call rgStarts  ; where steps start
  xor a          ; from step 0
  ld (RGI),a     ; the step

.anlp:
  ld a,(RGCOUNT)    ; the count
  ld hl,RGI      ; the step
  cp (hl)        ; all done?
  jr z,.anok     ; all proven
  ld a,(hl)      ; this step
  call rgRec     ; its record
  ld a,(hl)      ; its operation
  inc hl         ; its word
  ld e,(hl)      ; its low byte
  inc hl         ; its high byte
  ld d,(hl)      ; its word
  dec a          ; a load?
  jr z,.anld
  dec a          ; a literal?
  jr z,.anc
  dec a          ; a negation?
  jr z,.anneg
  dec a          ; NOT?
  jp z,.annot
  dec a          ; +?
  jr z,.anadd
  dec a          ; -?
  jp z,.ansub
  dec a          ; *?
  jp z,.anmul
  dec a          ; \?
  jp z,.andiv
  dec a          ; a relation?
  jp z,.anrel
  cp RG_ELEM-RG_REL
  jp z,.anel     ; an element
  cp RG_MOD-RG_REL
  jp z,.andiv    ; MOD
  cp RG_IFDV-RG_REL
  jp z,.anfd     ; / rounded down
  cp RG_E2-RG_REL
  jp z,.anel2    ; two subscripts
  jp .anlog      ; AND, OR, XOR

.anok:
  or a           ; all proven
  ret

; A load is any word.

.anld:
  ld hl,WordRng  ; -32768 to 32767
  ld de,RGA      ; the range
  ld bc,8        ; two bounds
  ldir           ; -32768 to 32767
  jr .anz        ; no power

; A literal is its own range, a power
; of two when its size is one.

.anc:
  ld hl,RGA      ; the range
  call rgExt2    ; both bounds
  bit 7,d        ; negative?
  call nz,rgNegW    ; its size
  call rgLog2    ; a power?
  ld a,0         ; not one
  jr c,.anp      ; not a power
  inc a          ; a power of two
  jr .anp        ; pack it

; Negation swaps the bounds and negates
; them, keeping a power of two.

.anneg:
  ld a,(RGI)     ; this step
  dec a          ; its operand
  push af        ; kept
  ld hl,RGB      ; its range
  call rgExp     ; the operand
  ld hl,RGB+4    ; its high
  ld de,RGA      ; the low bound
  ld bc,4        ; 4 bytes
  ldir           ; low = its high
  ld hl,RGB      ; its low
  ld c,4         ; 4 bytes
  ldir           ; high = its low
  ld hl,RGA      ; the low
  call rgNeg4    ; negated
  ld hl,RGA+4    ; the high
  call rgNeg4    ; negated
  pop af         ; the operand
  call rgFct     ; its descriptor
  inc hl         ; its power byte
  ld a,(hl)      ; into A
  and 1          ; its power of two
  jr .anp

; + and - work on the bounds.

.anadd:
  call rgAnLR    ; RGA left, RGB right
  ld hl,RGA      ; the low
  ld de,RGB      ; plus low
  call rgAdd4    ; low + low
  ld hl,RGA+4    ; the high
  ld de,RGB+4    ; plus high
  call rgAdd4    ; high + high
  jr .anz        ; no power

.ansub:
  call rgAnLR    ; both ranges
  ld hl,RGA      ; the low
  ld de,RGB+4    ; less high
  call rgSub4    ; low - high
  ld hl,RGA+4    ; the high
  ld de,RGB      ; less low
  call rgSub4    ; high - low

.anz:
  xor a          ; no power of two

.anp:
  ld (RGPOW),a   ; its power

; Pack RGA into the step's descriptor.

.annx:
  call rgPack    ; DE = the descriptor
  ret c          ; past 24 bits
  ld a,(RGI)     ; this step
  call rgFct     ; its descriptor
  ld (hl),e      ; the low byte
  inc hl         ; the next
  ld (hl),d      ; the high byte
  ld hl,RGI      ; the step
  inc (hl)       ; the next step
  jp .anlp       ; and on

; A product needs a constant right
; operand. Its bounds are the left
; ones times it, swapped when it is
; negative.

.anmul:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgOp      ; its operation
  cp RG_CONST    ; by a constant?
  jr z,.anmk     ; yes

; A product of two values, both words,
; is I16MUL's, which traps one past a
; word: any word, marked 2 in the high
; byte, which rgAdmit refuses unless
; the step is narrowed.

  call rgOpsW    ; both words?
  ret c          ; no
  ld a,2         ; I16MUL's mark

.anwd:
  ld hl,WordRng  ; -32768 to 32767
  ld de,RGA      ; the range
  ld bc,8        ; two bounds
  ldir
  jp .anp        ; the mark in A

; / rounded down, I16DIV's, from two
; words: at most the dividend's size,
; as \ by a value, and a divisor
; always zero is not provable. -32768 /
; -1 traps.

.anfd:
  call rgOpsW    ; both words?
  ret c          ; no
  jr .andiv      ; then as \ by a value

.anmk:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgValA    ; DE = the constant
  ld (RGNEW),de  ; kept: rgMul4 uses RGC
  ld a,(RGI)     ; this step
  sub 2          ; the left
  ld hl,RGA      ; into RGA
  call rgExp     ; the left one
  ld hl,RGA      ; the low
  ld de,(RGNEW)  ; the constant
  call rgMul4    ; low times it
  ret c          ; too big
  ld hl,RGA+4    ; the high
  ld de,(RGNEW)  ; the constant
  call rgMul4    ; high times it
  ret c          ; too big
  ld a,(RGNEW+1)    ; its sign
  rla            ; negative?
  jr nc,.anmp
  ld hl,RGA      ; the bounds
  ld b,4         ; 4 bytes

.answ:
  ld a,(hl)      ; a low byte
  push hl        ; kept
  inc hl         ; four on
  inc hl
  inc hl
  inc hl
  ld c,(hl)
  ld (hl),a      ; swap the bounds
  pop hl         ; back
  ld (hl),c      ; the high's
  inc hl         ; the next
  djnz .answ

.anmp:
  ld a,(RGI)     ; this step
  sub 2          ; the left
  call rgFct     ; its descriptor
  inc hl         ; its power byte
  ld b,(hl)      ; the left's power
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgFct     ; its descriptor
  inc hl         ; its power byte
  ld a,(hl)      ; into A
  and b          ; both powers of two?
  and 1          ; the flag
  jp .anp

; \ and MOD narrow both operands to
; words. A quotient is at most the
; dividend's size, or by a literal the
; bounds divided, truncated; a
; remainder has the dividend's sign
; and is smaller than the divisor. A
; divisor always zero is not provable.

.andiv:
  call rgAnLR    ; RGA left, RGB right
  ld hl,RGA      ; the dividend
  call rgClW     ; as a word
  ret c          ; never one
  ld hl,RGB      ; the divisor
  call rgClW     ; as a word
  ret c          ; never one
  ld hl,(RGB)    ; its size at most
  ld de,(RGB+4)
  call rgMaxA    ; HL = mb
  ld a,h         ; zero?
  or l
  scf            ; always: refused
  ret z
  ld (RGNEW),hl  ; mb
  ld hl,(RGA)    ; the dividend's
  ld de,(RGA+4)
  call rgMaxA    ; HL = ma
  ld (RGNEW+2),hl   ; ma
  ld a,(RGI)     ; this step
  call rgOp      ; its operation
  cp RG_MOD      ; MOD?
  jr z,.anmod
  cp RG_IFDV     ; / rounded down?
  jr z,.anqv     ; as by a value
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  call rgOp      ; its operation
  cp RG_CONST    ; a literal?
  jr nz,.anqv    ; no
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  call rgValA    ; DE = it
  ld (RGNEW+4),de   ; kept
  ld hl,(RGA)    ; the low
  call rgDivT    ; its quotient
  push hl        ; kept
  ld hl,(RGA+4)  ; the high
  ld de,(RGNEW+4)   ; the divisor
  call rgDivT    ; its quotient
  pop de         ; the low's
  call rgOrdS    ; DE low, HL high
  jr .anset      ; stored

; By a value: -ma to ma, as a word.

.anqv:
  ld hl,(RGNEW+2)   ; ma
  xor a          ; DE = -ma
  sub l
  ld e,a         ; its low byte
  sbc a,a
  sub h
  ld d,a         ; the low
  bit 7,h        ; 32768?
  jr z,.anset    ; no
  dec hl         ; 32767

; RGA = DE to HL.

.anset:
  push hl        ; the high
  ld hl,RGA      ; the low
  call rgExt     ; DE
  pop de         ; the high
  call rgExt     ; stored
  jp .anz        ; no power

; MOD: m = mb - 1 or ma, the smaller;
; -m when the dividend may be
; negative, else 0, to m when it may
; be positive, else 0.

.anmod:
  ld hl,(RGNEW)  ; mb
  dec hl         ; mb - 1
  ld de,(RGNEW+2)   ; ma
  call rgMinU    ; HL = m
  ld b,h         ; BC = m
  ld c,l
  ld de,0        ; the low
  ld a,(RGA+1)   ; the dividend's low
  rla            ; negative?
  jr nc,.am1     ; no: 0
  xor a          ; DE = -m
  sub c
  ld e,a         ; its low byte
  sbc a,a
  sub b
  ld d,a         ; its high byte

.am1:
  ld hl,(RGA+4)  ; the dividend's high
  bit 7,h        ; negative?
  jr nz,.am0     ; then 0
  ld a,h         ; zero?
  or l
  jr z,.am0      ; then 0
  ld h,b         ; m
  ld l,c
  jr .anset      ; stored

.am0:
  ld hl,0        ; the high
  jr .anset      ; stored

; NOT narrows its operand to a word
; and is -x - 1: the bounds swap and
; each is complemented.

.annot:
  ld a,(RGI)     ; this step
  dec a          ; its operand
  ld hl,RGA      ; into RGA
  call rgExp     ; its range
  ld hl,RGA      ; the range
  call rgClW     ; as a word
  ret c          ; never one
  ld hl,RGA      ; the low
  ld b,4         ; 4 bytes

.ntlp:
  ld a,(hl)      ; the low's byte
  push hl        ; kept
  inc hl         ; four on
  inc hl
  inc hl
  inc hl         ; the high's
  ld c,(hl)      ; its byte
  cpl            ; -low - 1
  ld (hl),a      ; the new high's
  pop hl         ; back
  ld a,c         ; the high's
  cpl            ; -high - 1
  ld (hl),a      ; the new low's
  inc hl         ; the next
  djnz .ntlp     ; 4 times
  jp .anz        ; no power

; An element narrows its subscript to a
; word and is any word.

.anel:
  ld a,(RGI)     ; this step
  dec a          ; its subscript
  ld hl,RGA      ; into RGA
  call rgExp     ; its range
  ld hl,RGA      ; the range
  call rgClW     ; as a word
  ret c          ; never one
  jp .anld       ; any word

; Two subscripts, each a word.

.anel2:
  call rgAnLR    ; RGA left, RGB right
  ld hl,RGA      ; the first
  call rgClW     ; as a word
  ret c          ; never one
  ld hl,RGB      ; the second
  call rgClW     ; as a word
  ret c          ; never one
  jp .anld       ; any word

; A relation is -1 or 0.

.anrel:
  ld hl,TruRng   ; -1 to 0
  ld de,RGA      ; the range
  ld bc,8        ; two bounds
  ldir           ; copied
  jp .anz        ; no power

; AND, OR and XOR narrow each operand
; to a word. Two truth values, -1 to
; 0, give one. AND with an operand
; never negative is 0 to its high, the
; lower of two; OR and XOR of two never
; negative are 0 to the high's bits all
; set; anything else is any word.

.anlog:
  call rgAnLR    ; RGA left, RGB right
  ld hl,RGA      ; the left
  call rgClW     ; as a word
  ret c          ; never one
  ld hl,RGB      ; the right
  call rgClW     ; as a word
  ret c          ; never one
  ld hl,RGA      ; four bounds
  ld b,4         ; to test

.lgtru:
  ld e,(hl)      ; a bound
  inc hl
  ld d,(hl)      ; DE = it
  inc hl
  inc hl         ; the next
  inc hl         ; bound
  inc de         ; -1 or 0 is 0 or 1
  ld a,e         ; its low byte
  and $FE        ; 0 or 1?
  or d           ; and high zero?
  jr nz,.lgnt    ; not a truth
  djnz .lgtru    ; all four
  jr .anrel      ; -1 to 0

.lgnt:
  ld a,(RGI)     ; this step
  call rgOp      ; its operation
  ld hl,(RGA+4)  ; the left's high
  ld de,(RGB+4)  ; the right's
  ld bc,(RGA)    ; the left's low
  cp RG_AND      ; AND?
  jr nz,.lgor    ; OR or XOR
  ld a,(RGB+1)   ; the right's sign
  rla            ; negative?
  jr c,.lgal     ; then the left's
  bit 7,b        ; the left too?
  jr nz,.lgbh    ; no: the right's
  or a           ; both: the lower
  sbc hl,de      ; left high less
  add hl,de      ; and back
  jr c,.lgset    ; the left's lower

.lgbh:
  ex de,hl       ; the right's high
  jr .lgset      ; 0 to it

.lgal:
  bit 7,b        ; the left never
  jr nz,.lgw     ; negative? else any
  jr .lgset      ; 0 to its high

.lgor:
  bit 7,b        ; the left negative?
  jr nz,.lgw     ; any word
  ld a,(RGB+1)   ; the right's sign
  rla            ; negative?
  jr c,.lgw      ; any word
  ld a,h         ; both highs'
  or d           ; bits
  ld h,a         ; the high byte
  ld a,l
  or e           ; the low byte
  ld l,a         ; HL = left | right
  ld b,15        ; fill below the top

.lgsm:
  ld d,h         ; HL | HL >> 1
  ld e,l
  srl d          ; halved
  rr e
  ld a,h         ; ORed in
  or d
  ld h,a         ; the high byte
  ld a,l
  or e           ; the low byte
  ld l,a
  djnz .lgsm     ; 15 times

.lgset:
  push hl        ; the high
  ld hl,RGA      ; the low
  ld de,0        ; is 0
  call rgExt     ; HL moves on
  pop de         ; the high
  call rgExt     ; stored
  jp .anz        ; no power

.lgw:
  ld hl,WordRng  ; any word
  ld de,RGA      ; the range
  ld bc,8        ; two bounds
  ldir           ; copied
  jp .anz        ; no power

TruRng:   DB    $FF,$FF,$FF,$FF
  DB 0,0,0,0

; Clamp the range at HL, a low and a
; high 32-bit bound, to a word, the
; part a narrowing keeps. Carry when
; no part of it is a word. Main
; registers change.

rgClW:
  push hl        ; the low
  call rgFitW    ; a word?
  pop hl
  push hl        ; the low
  jr z,.cw1      ; it is
  inc hl         ; its sign
  inc hl         ; byte
  inc hl
  ld a,(hl)      ; byte 3
  rla            ; carry: negative
  ccf            ; carry: above one
  jr c,.cwx      ; no part a word
  pop hl
  push hl        ; the low
  ld de,$8000    ; -32768
  call rgExt     ; the low

.cw1:
  pop hl         ; the low
  ld de,4        ; four on
  add hl,de      ; the high
  push hl        ; kept
  call rgFitW    ; a word?
  pop hl
  ret z          ; it is: no carry
  push hl        ; kept
  inc hl         ; its sign
  inc hl         ; byte
  inc hl
  ld a,(hl)      ; byte 3
  pop hl
  rla            ; carry: negative
  ret c          ; below one
  ld de,$7FFF    ; 32767
  call rgExt     ; the high
  or a           ; no carry
  ret

.cwx:
  pop hl         ; drop it
  ret            ; carry set

; HL = |HL|, 8000h staying itself. A
; changes.

rgAbs:
  bit 7,h        ; negative?
  ret z          ; no
  xor a          ; HL = -HL
  sub l
  ld l,a         ; its low byte
  sbc a,a
  sub h
  ld h,a         ; its high byte
  ret

; HL = the larger size of HL and DE,
; unsigned. A changes.

rgMaxA:
  call rgAbs     ; |HL|
  ex de,hl
  call rgAbs     ; |DE|

; HL = the larger of HL and DE,
; unsigned. DE changes.

rgMaxU:
  or a           ; HL - DE
  sbc hl,de
  add hl,de      ; carry: HL lower
  ret nc
  ex de,hl       ; DE is larger
  ret

; HL = the smaller of HL and DE,
; unsigned. DE changes.

rgMinU:
  or a           ; HL - DE
  sbc hl,de
  add hl,de      ; carry: HL lower
  ret c
  ex de,hl       ; DE is smaller
  ret

; DE = the lower, HL the higher of DE
; and HL, signed: the sign bits turned
; order them unsigned. A changes.

rgOrdS:
  push hl        ; kept
  push de
  ld a,h         ; turn both signs
  xor $80
  ld h,a         ; HL's
  ld a,d
  xor $80
  ld d,a         ; and DE's
  or a           ; HL - DE
  sbc hl,de      ; carry: HL lower
  pop de
  pop hl
  ret nc         ; in order
  ex de,hl       ; swapped
  ret

; HL = HL / DE truncated, signed, DE
; not zero; 32768 becomes 32767, as a
; word keeps it. A, B, C and DE change.

rgDivT:
  ld a,h         ; the signs
  xor d          ; differ?
  push af        ; bit 7: negative
  call rgAbs     ; |HL|
  ex de,hl
  call rgAbs     ; |DE|
  ex de,hl
  call rgUDiv    ; the size
  pop af         ; the sign
  rla            ; negative?
  jr c,.dtn
  bit 7,h        ; 32768?
  ret z
  dec hl         ; 32767
  ret

.dtn:
  xor a          ; HL = -HL
  sub l
  ld l,a         ; its low byte
  sbc a,a
  sub h
  ld h,a         ; its high byte
  ret

; HL = HL / DE, unsigned, DE from 1 to
; 32768, so the remainder never
; carries. A, B and C change.

rgUDiv:
  ld a,h         ; AC = the dividend
  ld c,l
  ld hl,0        ; the remainder
  ld b,16        ; bits

