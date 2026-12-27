; By a value: the right one into DE and
; CALL I16MUL, which traps a product
; past a word.

  call intHooks  ; the conversions
  ld c,0         ; no EX after POP
  call rgDeR     ; DE = the right
  ld de,I6_MUL   ; I16MUL
  call i16Call   ; CALL it
  jp .emnx       ; done

.emmk:
  ld a,(RGI)     ; this step
  dec a          ; the right
  call rgValA    ; DE = the constant
  ld a,d         ; its high byte
  or e           ; zero?
  jr nz,.emm1    ; no
  ld a,$21       ; LD HL,0
  rst $28     ; LD HL,0
  jp .emnx       ; done

.emm1:
  ld a,(RGI)     ; this step
  call rgChk     ; checked?
  jr nz,.emmc    ; yes
  call rgMulBy   ; unchecked
  jp .emnx       ; done

.emmc:
  bit 7,d        ; negative?
  jr z,.emmp     ; no
  call rgNegt    ; negated
  call rgNegW    ; its size

.emmp:
  call rgLog2    ; B = k
  ld a,$7C       ; LD A,H
  rst $08        ; emitted
  ld a,$C6       ; ADD A,n
  rst $08        ; emitted
  ld a,7         ; the window
  sub b          ; 7 - k
  call rgPow2    ; 2^(7-k)
  rst $08        ; emitted
  ld a,$FE       ; CP n
  rst $08        ; emitted
  ld a,8         ; its size
  sub b          ; 8 - k
  call rgPow2    ; 2^(8-k)
  rst $08        ; emitted
  ld a,$D2       ; JP NC,hook
  push bc        ; kept
  call rgHook    ; to the hook
  pop bc         ; back
  ld hl,TbAddHL  ; ADD HL,HL
  jp .emrp       ; k times

; \ by 2^k. A dividend never negative
; shifts in zeros: k SRL L for 8 bits,
; LD L,H and LD H,0 for 8 of them,
; else SRL H, RR L. One that may be
; negative first has BIT 7,H, JR Z and
; a bias of 2^k - 1, then LD L,H, LD
; A,H, RLA, SBC A,A, LD H,A for 8
; shifts, SRA L when it fits 8 bits
; signed, else SRA H, RR L.

.emdiv:
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  rst $10      ; its operation
  cp RG_CONST    ; a literal?
  jr nz,.emdrt   ; no: I16IDV
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  call rgValA    ; its value
  call rgLog2    ; a power of two?
  jr nc,.emdsh   ; yes: shifts

.emdrt:
  ld de,I6_IDV   ; I16IDV
  call rgEmRt    ; emitted
  jp .emnx       ; done

.emdsh:
  ld a,(RGI)     ; this step
  dec a          ; the divisor
  call rgValA    ; its value
  call rgLog2    ; B = k
  inc b          ; k zero?
  dec b          ; by 1?
  jp z,.emnx     ; by 1: nothing
  ld a,(RGI)     ; this step
  sub 2          ; the dividend
  call rgFct     ; its descriptor
  ld c,(hl)      ; the dividend's
  ld a,c         ; its width
  and $3F        ; its width
  bit 6,c        ; signed?
  jr nz,.eds     ; yes
  cp 9           ; a byte?
  jr nc,.edw     ; over 8 bits
  ld a,b         ; k
  cp 8           ; 8 or more?
  ld hl,TbSrlL   ; SRL L
  jp c,.emrp     ; k times
  rst $18        ; else L = 0
  DB 2,$2E,0     ; LD L,0
  jp .emnx       ; done

.edw:
  ld a,b         ; k
  cp 8           ; 8 or more?
  ld hl,TbSrlHL  ; SRL H: RR L
  jp c,.emrp     ; k times
  rst $18        ; a byte down
  DB 3,$6C,$26,0    ; LD L,H: LD H,0
  ld a,b         ; k
  sub 8          ; the shifts left
  ld b,a         ; less 8
  ld hl,TbSrlL   ; SRL L
  jp .emrp       ; k - 8 times

.eds:
  push af        ; its width
  push bc        ; kept
  ld a,(RGI)     ; this step
  rst $10      ; / rounded down?
  cp RG_IFDV     ; then no bias
  jr z,.edsh
  rst $18        ; the test
  DB 3,$CB,$7C,$28  ; BIT 7,H: JR Z
  ld de,1        ; one

.edb:
  sla e          ; doubled
  rl d           ; its high byte
  djnz .edb      ; k times
  dec de         ; the bias
  ld a,d         ; its high byte
  or a           ; zero?
  jr nz,.edbw    ; no: big
  ld a,e         ; its low byte
  cp 4           ; 4 or more?
  jr nc,.edbw    ; yes
  rst $08        ; JR past A INC HL
  ld b,a         ; times
  ld hl,TbIncHL  ; INC HL
  call rgRepT    ; emitted
  jr .edsh       ; then shifts

.edbw:
  ld a,4         ; JR past 4 bytes
  rst $08        ; emitted
  ld a,$11       ; LD DE,bias
  rst $28     ; emitted
  ld a,$19       ; ADD HL,DE
  rst $08        ; emitted

.edsh:
  pop bc         ; B = k
  pop af         ; the width
  ld c,a         ; its width
  ld a,b         ; k
  cp 8           ; 8 or more?
  jr c,.eds2     ; no
  rst $18        ; a byte down
  DB 5,$6C,$7C,$17,$9F,$67
  ld a,b         ; k
  sub 8          ; the shifts left
  ld b,a         ; less 8
  ld hl,TbSraL   ; SRA L
  jp .emrp       ; k - 8 times

.eds2:
  ld a,c         ; its width
  cp 9           ; 8 bits signed?
  ld hl,TbSraL   ; SRA L
  jp c,.emrp     ; to 8 bits
  ld hl,TbSraHL  ; SRA H: RR L
  jp .emrp       ; k times

; Emit the negation of HL: XOR A, SUB
; L, LD L,A, SBC A,A, SUB H, LD H,A.

rgNegt:
  rst $18        ; emitted
  DB 6,$AF,$95,$6F,$9F,$94,$67
  ret            ; done

; Emit JP with condition opcode A to
; the ILLEGAL QUANTITY hook.

rgHook:
  ld de,(NOUTERR)   ; its address
  jp emitW       ; after the opcode

; DE = the cell of the scalar recorded
; at A, bound now that the form is
; admitted. Main registers change.

rgCell:
  call rgRec     ; its record
  inc hl         ; its word
  ld a,(hl)      ; the low byte
  inc hl         ; the high
  ld h,(hl)      ; HL = its name
  ld l,a         ; the name's source
  call nameKey   ; DE, A its kind
  jp vCell       ; DE = the cell

; Z when step A's descriptor is never
; negative and fits 8 bits. A and HL
; change.

rgUByte:
  call rgFct     ; its descriptor
  ld a,(hl)      ; its low byte
  and $7F        ; width and sign
  cp 9           ; 9 or more?
  ccf            ; carry if not
  sbc a,a        ; 00h if to 8 bits
  ret            ; Z: a byte

; Add DE to HL modulo 2^16: nothing for
; 0, LD A,H, ADD A,n, LD H,A for a
; multiple of 256, INC HL or DEC HL to
; three times, else LD DE,n, ADD HL,DE.
; Main registers but DE change.

rgAddTo:
  ld a,d         ; the high byte
  or e           ; zero?
  ret z          ; zero
  ld a,e         ; the low byte
  or a           ; zero?
  jr nz,.at2     ; no
  rst $18        ; emitted
  DB 2,$7C,$C6   ; LD A,H: ADD A,n
  ld a,d         ; the high byte
  rst $08        ; emitted
  ld a,$67       ; LD H,A
  rst $08        ; emitted
  ret            ; done

.at2:
  ld hl,3        ; three
  add hl,de      ; -3 to 3 is 0 to 6
  ld a,h         ; the high byte
  or a           ; zero?
  jr nz,.atw     ; no
  ld a,l         ; the low byte
  cp 7           ; -3 to 3?
  jr nc,.atw     ; no
  sub 3          ; the constant
  jr c,.atd      ; negative
  ld b,a         ; times
  ld hl,TbIncHL  ; INC HL
  jr rgRepT      ; emitted

.atd:
  neg            ; times
  ld b,a         ; times
  ld hl,TbDecHL  ; DEC HL
  jr rgRepT      ; emitted

.atw:
  ld a,$11       ; LD DE,n
  rst $28     ; emitted
  ld a,$19       ; ADD HL,DE
  rst $08        ; emitted
  ret            ; done

; Emit the sequence at HL, a count and
; its bytes, B times. Main registers
; change.

rgRepT:
  inc b          ; test B
  dec b          ; zero?
  ret z          ; nothing

.rtlp:
  push bc        ; the count
  push hl        ; the sequence
  ld b,(hl)      ; its length
  inc hl         ; its bytes
  call emitHb    ; emitted
  pop hl         ; the sequence
  pop bc         ; the count
  djnz .rtlp     ; B times
  ret            ; done

TbIncL:   DB    1,$2C
TbDecL:   DB    1,$2D
TbIncHL:  DB    1,$23
TbDecHL:  DB    1,$2B
TbAddHL:  DB    1,$29
TbSrlL:   DB    2,$CB,$3D
TbSraL:   DB    2,$CB,$2D
TbSrlHL:  DB    4,$CB,$3C,$CB,$1D
TbSraHL:  DB    4,$CB,$2C,$CB,$1D

; A = 2^A, A from 0 to 7. B survives.

rgPow2:
  push bc        ; kept
  ld b,a         ; the power
  ld a,1         ; one
  inc b          ; plus one

.p2lp:
  dec b          ; one less
  jr z,.p2x      ; done
  add a,a        ; doubled
  jr .p2lp       ; and on

.p2x:
  pop bc         ; back
  ret            ; A = 2^A

; HL times DE modulo 2^16: negate for a
; negative DE, then for 2^k, k ADD
; HL,HL, LD H,L and LD L,0 for 8 of
; them; else LD D,H, LD E,L and an ADD
; HL,HL for each bit after the top, with
; ADD HL,DE for each one bit. Main
; registers change.

rgMulBy:
  bit 7,d        ; negative?
  jr z,.mb1      ; no
  call rgNegt    ; negated
  call rgNegW    ; its size
  ld b,15        ; 2^15
  jr c,.mbp      ; 8000h is 2^15

.mb1:
  call rgLog2    ; B = k
  jr c,.mbsa     ; not a power

.mbp:
  ld a,b         ; k
  cp 8           ; 8 or more?
  jr c,.mbs      ; no
  rst $18        ; a byte up
  DB 3,$65,$2E,0    ; LD H,L: LD L,0
  ld a,b         ; k
  sub 8          ; the shifts left
  ld b,a         ; less 8

.mbs:
  ld hl,TbAddHL  ; ADD HL,HL
  jp rgRepT      ; k times

.mbsa:
  rst $18        ; emitted
  DB 2,$54,$5D   ; LD D,H: LD E,L
  ld b,16        ; bits

.mbt:
  dec b          ; one fewer
  sla e          ; shift DE
  rl d           ; past the top bit
  jr nc,.mbt     ; until the top

.mbl:
  inc b          ; bits left
  dec b          ; zero?
  ret z          ; done
  ld a,$29       ; ADD HL,HL
  rst $08        ; emitted
  sla e          ; the next bit
  rl d           ; the next bit
  jr nc,.mbn     ; clear
  ld a,$19       ; ADD HL,DE
  rst $08        ; emitted

.mbn:
  dec b          ; one fewer
  jr .mbl        ; and on
