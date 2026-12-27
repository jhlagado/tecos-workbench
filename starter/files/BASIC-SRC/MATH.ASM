%include "CLASSES.INC"
%include "CONSOLE.INC"
%include "BINARY.INC"
%include "FLOOR.INC"
%include "INTEGER.INC"
Origin    EQU   CB_MF+1*Shift
  ORG Origin
RT_CTX    EQU   XRT_CTX+2*Shift
GORAIS    EQU   XGORAIS+3*Shift
F32BIN    EQU   XBin+4*Shift
F32FLO    EQU   XFloor+5*Shift
F32I16    EQU   CB_I16+I6_TOI+6*Shift
I16F32    EQU   CB_I16+I6_TOF+6*Shift

; The maths functions: SQR, LOG, EXP,
; COS, SIN, TAN, ATN and ^. RND is
; linked separately. These functions
; are built on the f32 operations of the
; binary adapter and the floor. SQR is
; correctly rounded, the series are
; within 4 ULP and ^ loses accuracy as
; y*LOG(x) grows, see differences.md.
; This file and mathfn2.asm assemble
; as one module. The imports are the
; console context, the transfer
; module's error raise, the binary
; adapter, the floor and the 16-bit
; conversions.

; The work is done in 4-byte f32 cells
; from MVBASE: eight work cells, then
; the constants. The argument goes into
; VX and the result comes out of VR.
; Most sequences are scripts of 3-byte
; steps, the operation, the destination
; cell and the source cell, which MFRUN
; runs until an FFh byte.

; Every routine here may change the main
; registers. The adapters keep IX, IY
; and the alternates, and so does this
; code. The cells are static, so a call
; must finish before another starts. An
; error goes through GORAIS, which never
; returns.

; Cell numbers in the scripts.

VX        EQU   0
VY        EQU   1
VR        EQU   2
VA        EQU   3
VB        EQU   4
VC        EQU   5
VZ        EQU   6
VS        EQU   7
KONE      EQU   8
KHALF     EQU   9
KTWO      EQU   10
KLOG2E    EQU   11
KLN2HI    EQU   12
KLN2LO    EQU   13
KSQRT2    EQU   14
KTAN15    EQU   15
KSQRT3    EQU   16
KPI6      EQU   17
KPI2      EQU   18
KTWOOPI   EQU   19
KQUART    EQU   20
KFOUR     EQU   21
KMAXEXP   EQU   22
KMINEXP   EQU   23
KP1       EQU   24
KP2       EQU   25
KP3       EQU   26
KPI4M     EQU   27
K64       EQU   28

; Script operations: the first four are
; F32BIN's own numbers.

OADD      EQU   0
OSUB      EQU   1
OMUL      EQU   2
ODIV      EQU   3
OMOV      EQU   4
OFLR      EQU   5

; Function A of the f32 at HL: 0 SQR,
; 2 LOG, 3 EXP, 4 COS, 5 SIN, 6 TAN,
; 7 ATN. RND uses its own entry, so
; reserved slot 1 raises quantity. The
; result replaces the argument.

MF_FN:
  ld (MFDST),hl  ; result slot
  push af        ; the function
  ld de,MVBASE   ; the argument is VX
  ld bc,4
  ldir
  pop af
  ld hl,MFTAB    ; the routines
  add a,a        ; two bytes each
  ld e,a
  ld d,0         ; table offset
  add hl,de      ; its entry
  ld e,(hl)
  inc hl
  ld d,(hl)      ; its address
  ex de,hl       ; HL = the routine
  call MFJP      ; run it

; Copy VR to the slot at MFDST, where
; MF_FN and MF_POW finish.

MFOUT:
  ld hl,MVBASE+4*VR
  ld de,(MFDST)  ; the slot
  ld bc,4        ; one f32 value
  ldir
  ret

MFJP:
  jp (hl)        ; enter the routine

; x^y with HL at the f32 x, which the
; result replaces, and DE at y.

MF_POW:
  ld (MFDST),hl  ; result slot
  push de
  ld de,MVBASE   ; x is VX
  ld bc,4
  ldir
  pop hl
  ld de,MVBASE+4*VY
  ld bc,4        ; y is VY
  ldir
  call FPOW      ; VR = x^y
  jr MFOUT

; Run the script at HL. Each step is
; destination = destination op source,
; through F32BIN, or a copy, or a floor
; of the destination in place, whose
; source byte is unused.

MFRUN:
  ld a,(hl)      ; the operation
  cp $FF         ; the end?
  ret z
  inc hl
  ld c,(hl)      ; destination cell
  inc hl
  ld b,(hl)      ; source cell
  inc hl
  push hl        ; the next step
  push af        ; keep the op
  ld a,b
  call MVADDR    ; HL = the source
  push hl
  ld a,c
  call MVADDR    ; HL = destination
  pop de         ; DE = the source
  pop af         ; the op again
  cp OMOV        ; a copy?
  jr z,MFRMOV
  cp OFLR        ; a floor?
  jr z,MFRFLR
  call F32BIN    ; HL = HL op DE
  jr MFRNXT

MFRMOV:
  ex de,hl       ; from source
  ld bc,4        ; to destination
  ldir
  jr MFRNXT

MFRFLR:
  call F32FLO    ; in place

MFRNXT:
  pop hl         ; the next step
  jr MFRUN

; HL = the address of cell A. DE
; changes.

MVADDR:
  ld l,a         ; cell number
  ld h,0
  add hl,hl
  add hl,hl      ; four bytes a cell
  ld de,MVBASE   ; first cell
  add hl,de      ; its address
  ret

; Classify cell A: return A = 0 for
; zero, 1 positive, FFh negative, with
; the flags of an OR. A zero exponent
; is zero, as the profile flushes
; subnormals. HL, BC and DE change.

MFTST:
  call MVADDR
  inc hl
  inc hl         ; byte 2
  ld a,(hl)
  and $80        ; exponent bit 0
  ld b,a
  inc hl         ; byte 3
  ld a,(hl)      ; sign and exponent
  ld c,a
  and $7F        ; exponent bits 7-1
  or b           ; zero exponent?
  ret z          ; A = 0
  ld a,c
  rlca           ; sign to carry
  sbc a,a        ; FFh if negative
  or 1           ; else 1
  ret

; VR = the polynomial at HL in cell A,
; by Horner's rule. The table is a
; count, then the f32 coefficients,
; highest power first. The count must
; be at least 2.

MFPOLY:
  ld (MFPX),a    ; x cell
  ld b,(hl)      ; coefficient count
  inc hl         ; coefficients
  ld de,MVBASE+4*VR
  push bc
  ld bc,4        ; VR = the first
  ldir
  pop bc         ; count back
  dec b          ; the rest

MFPLOOP:
  push bc        ; loop count
  push hl        ; the next one
  ld a,(MFPX)
  call MVADDR    ; HL = x
  ex de,hl       ; DE = x
  ld hl,MVBASE+4*VR
  ld a,OMUL      ; multiply
  call F32BIN    ; VR = VR * x
  pop de         ; the coefficient
  push de
  ld hl,MVBASE+4*VR
  ld a,OADD      ; add
  call F32BIN    ; VR = VR + c
  pop hl
  ld de,4        ; one coefficient
  add hl,de      ; the next
  pop bc
  djnz MFPLOOP   ; next term
  ret

; SQR, correctly rounded: the exact
; integer square root of the mantissa
; shifted 24 bits up, a 24-bit root,
; rounded on its remainder. An odd
; exponent's mantissa is halved first,
; so the exponent halves exactly. A
; negative argument is ILLEGAL
; QUANTITY and zero gives zero.

FSQR:
  ld a,VX        ; the argument
  call MFTST
  or a           ; zero?
  jp z,MFZERO    ; zero stays zero
  inc a          ; negative?
  jp z,MFIQ
  ld hl,MQ       ; mantissa << 24
  xor a

; MQ, MROOT and MREM lie together.

  ld b,13

MSQZ:
  ld (hl),a      ; all clear
  inc hl
  djnz MSQZ
  ld hl,MVBASE   ; VX
  ld a,(hl)      ; byte 0
  ld (MQ+3),a    ; mantissa low
  inc hl
  ld a,(hl)      ; byte 1
  ld (MQ+4),a
  inc hl
  ld a,(hl)      ; byte 2
  ld c,a         ; exponent bit 0
  or $80         ; the hidden bit
  ld (MQ+5),a
  inc hl         ; byte 3
  ld a,(hl)      ; exponent high bits
  rl c           ; bit 0 to carry
  rla            ; A = exponent e
  ld l,a
  ld h,0         ; e as a word

; The result's biased exponent is
; (e+127)/2, rounded down.

  ld de,127
  add hl,de      ; e + 127
  srl h
  rr l           ; halved
  ld (MSQEX),hl
  rra            ; e odd?
  jr nc,MSQEVN
  ld hl,MQ+5     ; then halve MQ
  ld b,6         ; six bytes
  or a           ; a 0 comes in

MSQSR:
  rr (hl)        ; shift right
  dec hl
  djnz MSQSR     ; whole buffer

; One root bit a pass, from two bits of
; MQ: the digit-by-digit square root.

MSQEVN:
  ld b,24        ; result bits

MSQBIT:
  push bc        ; bit count
  call MSQIN     ; two bits of MQ
  call MSQIN     ; into MREM
  ld hl,MROOT    ; MT = MROOT*4+1
  ld de,MT
  ld bc,3
  ldir           ; root low bytes
  xor a          ; high byte 0
  ld (de),a      ; MT high byte
  call MTSHL
  call MTSHL     ; times four
  ld hl,MT
  set 0,(hl)     ; plus one
  ld hl,MREM     ; minuend
  ld de,MT
  or a           ; no extra borrow
  call MSUB4     ; MREM - MT
  jr nc,MSQONE   ; it fitted
  ld hl,MREM     ; put it back
  ld de,MT
  call MADD4     ; restore it
  or a           ; a 0 bit
  jr MSQSET

MSQONE:
  scf            ; a 1 bit

MSQSET:
  ld hl,MROOT
  ld b,3         ; three bytes

MSQRL:
  rl (hl)        ; root = root*2+bit
  inc hl
  djnz MSQRL
  pop bc         ; bit count
  djnz MSQBIT    ; next bit

; Round up when the remainder exceeds
; the root: then the exact root is past
; the halfway point.

  ld hl,MROOT
  ld de,MT
  ld bc,3
  ldir           ; root copy
  xor a
  ld (de),a      ; MT = root
  ld hl,MREM     ; remainder
  ld de,MT
  scf            ; MREM - MT - 1
  call MSUB4
  jr c,MSQPACK   ; not above it
  ld hl,MROOT    ; round up
  ld b,3

MSQINC:
  inc (hl)       ; root + 1
  jr nz,MSQPACK
  inc hl         ; carry on
  djnz MSQINC
  ld a,$80       ; 2^24: renormalise
  ld (MROOT+2),a
  ld hl,(MSQEX)  ; one more
  inc hl
  ld (MSQEX),hl

MSQPACK:
  ld hl,MROOT
  ld de,MVBASE+4*VR
  ld a,(hl)      ; root byte 0
  ld (de),a      ; low byte
  inc hl
  inc de
  ld a,(hl)      ; root byte 1
  ld (de),a
  inc hl
  inc de         ; result byte 2
  ld a,(MSQEX)   ; exponent
  ld c,a
  ld a,(hl)      ; root byte 2
  and $7F        ; drop the hidden bit
  rr c           ; exponent bit 0
  jr nc,MSQP2
  or $80         ; goes to bit 7

MSQP2:
  ld (de),a
  inc de         ; result byte 3
  ld a,c         ; exponent bits 7-1
  ld (de),a      ; and sign 0
  ret

; Shift MQ left one bit, its top bit
; into the bottom of MREM.

MSQIN:
  ld hl,MQ
  ld b,6         ; six bytes
  or a           ; a 0 comes in

MSQL1:
  rl (hl)
  inc hl         ; next byte
  djnz MSQL1
  ld hl,MREM
  ld b,4         ; the top bit enters

MSQL2:
  rl (hl)
  inc hl
  djnz MSQL2     ; next byte
  ret

; MT = MT * 2.

MTSHL:
  ld hl,MT
  ld b,4         ; four bytes
  or a           ; a 0 comes in

MTSL1:
  rl (hl)
  inc hl         ; next byte
  djnz MTSL1
  ret

; (HL) = (HL) - (DE) - carry, 4 bytes.
; Carry out is the borrow. A, BC, DE
; and HL change.

MSUB4:
  ld b,4         ; four bytes

MSUB1:
  ld a,(de)
  ld c,a         ; subtrahend
  ld a,(hl)      ; minuend
  sbc a,c        ; one byte
  ld (hl),a
  inc hl         ; next byte
  inc de
  djnz MSUB1
  ret            ; carry = borrow

; (HL) = (HL) + (DE), 4 bytes. A, BC,
; DE and HL change.

MADD4:
  ld b,4         ; four bytes
  or a           ; no carry in

MADD1:
  ld a,(de)
  ld c,a         ; addend
  ld a,(hl)      ; augend
  adc a,c        ; one byte
  ld (hl),a
  inc hl         ; next byte
  inc de
  djnz MADD1
  ret

%include "EXPLOG.ASM"

ModEnd:
Exports:
  DB "ZMF EQU ",0
  DW ModEnd-Origin
  DB "MF_ENT EQU ",0
  DW MF_FN-Origin
  DB "MF_PWR EQU ",0
  DW MF_POW-Origin
  DW $-Exports
  DB $FE
