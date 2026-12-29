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

.udl:
  sla c          ; the next bit
  rla            ; into carry
  adc hl,hl      ; onto the remainder
  sbc hl,de      ; less the divisor
  jr c,.udb      ; too much
  inc c          ; a quotient bit
  jr .udn

.udb:
  add hl,de      ; put it back

.udn:
  djnz .udl      ; 16 times
  ld h,a         ; HL = quotient
  ld l,c
  ret

; Carry unless both operands of step
; RGI fit a word. A and HL change.

rgOpsW:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgFits    ; a word?
  ret c          ; no
  call rgStP     ; its start
  dec a          ; the left's end
  jp rgFits      ; a word?

; RGA = the left operand's range and
; RGB the right one's. Main registers
; change.

rgAnLR:
  call rgStP     ; the right one's start
  dec a          ; the left one's end
  ld hl,RGA      ; into RGA
  call rgExp     ; its range
  ld a,(RGI)     ; this step
  dec a          ; the right
  ld hl,RGB      ; into RGB
  jr rgExp       ; its range

; Expand the prior step into RGA and
; clamp it to a word. rgClA clamps RGA;
; rgAnAB expands and clamps both sides.

rgAnA:
  ld a,(RGI)     ; this step
  dec a          ; its operand
  ld hl,RGA      ; into RGA
  call rgExp     ; its range

rgClA:
  ld hl,RGA      ; the range
  jp rgClW       ; as a word

rgAnAB:
  call rgAnLR    ; RGA left, RGB right
  call rgClA     ; left as a word
  ret c          ; never one
  ld hl,RGB      ; the right
  jp rgClW       ; as a word

WordRng:  DB    0,$80,$FF,$FF
  DB $FF,$7F,0,0

; Write the range of record A to the 8
; bytes at HL: a literal's value twice,
; or the bounds its descriptor gives,
; -2^(w-1) to 2^(w-1)-1 when it may be
; negative and 0 to 2^w-1 when not.
; Main registers change.

rgExp:
  push hl        ; the target
  ld c,a         ; the step
  rst $10      ; its operation
  cp RG_CONST    ; a literal?
  jr nz,.exd     ; not a literal
  ld a,c         ; the step
  call rgValA    ; DE = its value
  pop hl         ; the target
  jr rgExt2      ; both bounds

.exd:
  ld a,c         ; the step
  call rgFct     ; its descriptor
  ld c,(hl)      ; the descriptor
  pop hl         ; the target
  push hl        ; kept
  ld b,8         ; 8 bytes

.exz:
  ld (hl),0      ; both bounds zero
  inc hl         ; the next
  djnz .exz      ; all zero
  ld a,c         ; the descriptor
  and $3F        ; the width
  bit 6,c        ; signed?
  jr z,.exu      ; no
  dec a          ; less the sign

.exu:
  ld b,a         ; the ones
  pop hl         ; the target
  push hl        ; kept
  inc hl         ; four on
  inc hl
  inc hl
  inc hl         ; the high bound
  inc b          ; B is 0?
  dec b
  jr z,.exn      ; no ones

.exs:
  push hl        ; kept
  scf            ; shift in a one
  rl (hl)        ; byte 0
  inc hl
  rl (hl)        ; byte 1
  inc hl
  rl (hl)        ; byte 2
  inc hl
  rl (hl)        ; byte 3
  pop hl         ; back
  djnz .exs      ; n times

.exn:
  ex de,hl       ; DE = the high bound
  pop hl         ; HL = the low one
  bit 6,c        ; may be negative?
  ret z          ; low stays 0
  ld b,4         ; 4 bytes

.exc:
  ld a,(de)      ; the high's byte
  cpl            ; -high - 1
  ld (hl),a      ; the low's
  inc hl         ; the next
  inc de         ; of each
  djnz .exc      ; 4 times
  ret

; Both 4-byte bounds at HL = DE.

rgExt2:
  call rgExt     ; the low bound

; The 4 bytes at HL = DE, sign
; extended. HL moves past them; A
; changes.

rgExt:
  ld (hl),e      ; the low byte
  inc hl
  ld (hl),d      ; the high byte
  inc hl
  ld a,d         ; its sign
  rla            ; into carry
  sbc a,a        ; the sign
  ld (hl),a      ; byte 2
  inc hl
  ld (hl),a      ; byte 3
  inc hl         ; past them
  ret

; DE = the descriptor of RGA's range,
; with D = RGPOW, or carry past 24
; bits. Main registers change.

rgPack:
  ld a,(RGA+3)   ; the low's top
  rla            ; may be negative?
  jr c,.pks      ; negative
  ld hl,RGA+4    ; the high bound
  call rgBits    ; A = the high's length
  or a           ; zero?
  jr nz,.pkw     ; no
  inc a          ; at least 1
  jr .pkw        ; 1 bit

.pks:
  ld hl,RGA      ; the low bound
  ld de,RGT      ; its complement
  ld b,4         ; 4 bytes

.pkc:
  ld a,(hl)      ; a byte
  cpl            ; -low - 1
  ld (de),a      ; stored
  inc hl         ; the next
  inc de         ; of each
  djnz .pkc      ; 4 times
  ld hl,RGT      ; -low - 1
  call rgBits    ; its length
  ld c,a         ; kept
  ld a,(RGA+7)   ; the high's top
  rla            ; the high negative?
  jr c,.pks2     ; negative
  ld hl,RGA+4    ; the high
  push bc        ; kept
  call rgBits    ; its length
  pop bc         ; back
  cp c           ; the longer one
  jr c,.pks2     ; shorter
  ld c,a         ; the longer

.pks2:
  ld a,c         ; the length
  inc a          ; and the sign
  cp 25          ; over 24?
  ccf            ; carry if so
  ret c          ; past 24 bits
  or $40         ; may be negative
  jr .pkf

.pkw:
  cp 25          ; over 24?
  ccf            ; carry if so
  ret c          ; too wide

.pkf:
  or $80         ; a whole number
  ld e,a         ; the low byte
  ld a,(RGPOW)   ; the power flag
  ld d,a         ; the high byte
  or a           ; carry clear
  ret

; A = the bit length of the 4-byte
; nonnegative value at HL. C and HL
; change.

rgBits:
  inc hl         ; byte 1
  inc hl         ; byte 2
  inc hl         ; its top byte
  ld c,32        ; bits so far

.bbyte:
  ld a,(hl)      ; this byte
  or a           ; zero?
  jr nz,.btop    ; no: its bits
  dec hl         ; the one below
  ld a,c         ; the count
  sub 8          ; 8 fewer
  ld c,a         ; kept
  jr nz,.bbyte   ; more bytes
  ret            ; zero

.btop:
  rla            ; the top bit
  jr c,.bdone    ; its top bit
  dec c          ; one fewer
  jr .btop       ; and on

.bdone:
  ld a,c         ; the length
  ret

; Z when the 4 bytes at HL are a
; signed word. A and HL change.

rgFitW:
  inc hl         ; byte 1
  ld a,(hl)      ; its byte
  rla
  sbc a,a        ; byte 1's sign
  inc hl         ; byte 2
  cp (hl)        ; the same?
  ret nz         ; no
  inc hl         ; byte 3
  cp (hl)        ; the same?
  ret

; The 4 bytes at HL += those at DE. A,
; B, DE and HL change.

rgAdd4:
  ld b,4         ; 4 bytes
  or a           ; no carry in

.a4lp:
  ld a,(de)      ; its byte
  adc a,(hl)     ; plus ours
  ld (hl),a      ; stored
  inc hl         ; the next
  inc de
  djnz .a4lp     ; 4 times
  ret

; The 4 bytes at HL -= those at DE. A,
; B, C, DE and HL change.

rgSub4:
  ld b,4         ; 4 bytes
  or a           ; no borrow in

.s4lp:
  ld a,(de)
  ld c,a         ; the subtrahend
  ld a,(hl)
  sbc a,c        ; with the borrow
  ld (hl),a      ; stored
  inc hl         ; the next
  inc de
  djnz .s4lp     ; 4 times
  ret

; The 4 bytes at HL negated. A, B and
; HL change.

rgNeg4:
  ld b,4         ; 4 bytes
  or a           ; no borrow in

.n4lp:
  ld a,0
  sbc a,(hl)     ; 0 - it
  ld (hl),a      ; stored
  inc hl         ; the next
  djnz .n4lp     ; 4 times
  ret

; The 4 bytes at HL, below 2^24 in
; size, times DE. Carry when the
; product's size reaches 2^24. Main
; registers change.

rgMul4:
  push hl        ; the value
  ld (RGC),de    ; the constant
  ld de,RGM      ; its copy
  ld bc,4        ; 4 bytes
  ldir           ; RGM = the value
  ld a,(RGM+3)   ; its top byte
  ld hl,RGC+1    ; the constant's
  xor (hl)       ; signs differ?
  ld (RGSG),a    ; the product's sign
  ld a,(RGM+3)   ; its top byte
  rla            ; negative?
  ld hl,RGM      ; the copy
  call c,rgNeg4  ; its size
  ld de,(RGC)    ; the constant
  bit 7,d        ; negative?
  call nz,rgNegW    ; the constant's
  ld (RGC),de    ; its size
  ld hl,RGP      ; the product
  ld b,4         ; 4 bytes

.m4z:
  ld (hl),0      ; the product so far
  inc hl         ; the next
  djnz .m4z      ; all zero
  ld b,16        ; bits

.m4lp:
  push bc        ; the count
  ld hl,RGP      ; the product
  ld b,4         ; 4 bytes
  or a           ; no carry in

.m4db:
  rl (hl)        ; doubled
  inc hl         ; the next
  djnz .m4db     ; 4 times
  ld hl,(RGC)    ; the constant
  add hl,hl      ; the next bit
  ld (RGC),hl    ; shifted
  jr nc,.m4no    ; bit clear
  ld hl,RGP      ; the product
  ld de,RGM      ; plus the value
  call rgAdd4    ; add the value

.m4no:
  pop bc         ; the count
  ld a,(RGP+3)   ; its top byte
  or a           ; reached 2^24?
  jr nz,.m4ov    ; reached 2^24
  djnz .m4lp     ; 16 bits
  ld a,(RGSG)    ; the sign
  rla            ; negative?
  ld hl,RGP      ; the product
  call c,rgNeg4
  pop de         ; the value's place
  ld hl,RGP      ; the product
  ld bc,4        ; 4 bytes
  ldir           ; copied back
  or a           ; carry clear
  ret

.m4ov:
  pop hl         ; the value's place
  scf            ; too big
  ret            ; refused
