; The maths functions: SQR, LOG, EXP,
; COS, SIN, TAN, ATN and ^. RND is
; in the interpreter. These functions
; are built on the f32 operations of the
; binary adapter and the floor. SQR is
; correctly rounded, the series are
; within 4 ULP and ^ loses accuracy as
; y*LOG(x) grows, see differences.md.
; The maths routines follow the loader
; and share these cell numbers.

; The work is done in 4-byte f32 cells:
; eight work cells from MVBASE and then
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


; Function A updates the f32 at HL.
; In order, SQR, reserved, LOG, EXP,
; COS, SIN, TAN and ATN. RND has its
; own entry.

MF_FN:
  ld (MFDST),hl  ; result slot
  ld de,MVBASE   ; the argument is VX
  call copy4     ; A is kept
  ld hl,MFTAB    ; the routines
  add a,a        ; two bytes each
  ld e,a
  ld d,0
  add hl,de
  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl       ; HL = the routine
  call MFJP

; Copy VR to the slot at MFDST, where
; MF_FN and MF_POW finish.

MFOUT:
  ld hl,MVBASE+4*VR
  ld de,(MFDST)

  jr copy4

MFJP:
  jp (hl)

; x^y with HL at the f32 x, which the
; result replaces, and DE at y. VY is
; the cell after VX.

MF_POW:
  ld (MFDST),hl  ; result slot
  push de
  ld de,MVBASE
  call copy4     ; x is VX
  pop hl
  call copy4     ; y is VY
  call FPOW      ; VR = x^y
  jr MFOUT

; Run the script after the call. A step
; is two bytes, the operation with the
; destination cell and then the source.
; Bit 7 marks the last step. A floor
; works in place on its destination.
; Return past the script with the last
; destination classified as by MFTST.

mAdd      EQU   0
mSub      EQU   8
mMul      EQU   16
mDiv      EQU   24
mMov      EQU   32
mFlr      EQU   40
mEnd      EQU   128

MFRUN:
  pop hl         ; the script

mfStep:
  ld c,(hl)      ; operation and cell
  inc hl
  ld a,(hl)      ; source cell
  inc hl
  push hl        ; the next step
  call MVADDR    ; A is kept
  cp KONE        ; a work cell?
  jr c,mfSource
  ld de,MVSKIP   ; on to the constants
  add hl,de
mfSource:
  push hl        ; the source
  ld a,c
  and 7
  call MVADDR    ; HL = destination
  pop de         ; DE = the source
  push bc
  ld a,c
  rrca
  rrca
  rrca
  and 7          ; the operation
  cp 4
  jr nc,mfMove
  call F32BIN    ; HL = HL op DE
  jr mfNext

mfMove:
  jr nz,mfFloorD
  ex de,hl
  call copy4
  jr mfNext

mfFloorD:
  call F32FLO    ; in place

mfNext:
  pop bc
  pop hl         ; the next step
  bit 7,c
  jr z,mfStep
  push hl        ; the return
  ld a,c
  and 7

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

; HL = the address of work cell A. DE
; changes.

MVADDR:
  ld l,a         ; cell number
  ld h,0
  add hl,hl
  add hl,hl      ; four bytes a cell
  ld de,MVBASE   ; first cell
  add hl,de
  ret

; VR = the polynomial in cell VZ whose
; table follows the call, by Horner's
; rule. The table is the count of terms
; after the first, then the f32
; coefficients, highest power first.

MFPOLY:
  pop hl         ; the table
  ld b,(hl)
  inc hl
  ld de,MVBASE+4*VR
  push bc
  call copy4     ; VR = the first
  pop bc

mfTerm:
  push bc        ; terms to go
  push hl        ; the coefficient
  ld hl,MVBASE+4*VR
  ld de,MVBASE+4*VZ
  ld a,2
  call F32BIN    ; VR = VR * z
  pop de
  push de
  ld hl,MVBASE+4*VR
  xor a
  call F32BIN    ; VR = VR + c
  pop hl
  ld de,4
  add hl,de      ; the next
  pop bc
  djnz mfTerm
  jp (hl)        ; past the table

; SQR, correctly rounded: the exact
; integer square root of the mantissa
; shifted 24 bits up, a 24-bit root,
; rounded on its remainder. An odd
; exponent's mantissa is halved first,
; so the exponent halves exactly. A
; negative argument is ILLEGAL
; QUANTITY and zero gives zero.

FSQR:
  ld a,VX
  call MFTST
  jp z,MFZERO    ; zero stays zero
  jp m,MFIQ
  ld hl,MQ       ; mantissa << 24

; MQ, MREM and MROOT lie together.

  ld b,13
  call edZero
  ld hl,MVBASE   ; VX
  ld de,MQ+3
  ldi            ; mantissa low bytes
  ldi
  ld a,(hl)      ; byte 2
  ld c,a         ; exponent bit 0
  or $80         ; the hidden bit
  ld (de),a
  inc hl         ; byte 3
  ld a,(hl)      ; exponent high bits
  rl c           ; bit 0 to carry
  rla            ; A = exponent e

; The result's biased exponent is
; (e+127)/2, rounded down. An even sum
; is an odd e.

  add a,127
  rra
  ld (MSQEX),a
  jr c,MSQEVN
  ld hl,MQ+5     ; then halve MQ
  ld b,6         ; six bytes
  or a           ; a 0 comes in

MSQSR:
  rr (hl)
  dec hl
  djnz MSQSR

; One root bit a pass, from two bits of
; MQ: the digit-by-digit square root.

MSQEVN:
  ld b,24        ; result bits

MSQBIT:
  push bc
  call MSQIN     ; two bits of MQ
  call MSQIN     ; into MREM
  call MSQCPY    ; MT = MROOT*4+1
  call MTSHL
  call MTSHL
  ld hl,MT
  set 0,(hl)
  or a           ; no extra borrow
  call MSUB4     ; MREM - MT
  ccf            ; a 1 bit if it fits
  jr c,MSQSET
  call MADD4     ; put it back
  or a           ; a 0 bit

MSQSET:
  ld hl,MROOT
  ld b,3
  call MSHL      ; root = root*2+bit
  pop bc
  djnz MSQBIT

; Round up when the remainder exceeds
; the root: then the exact root is past
; the halfway point.

  call MSQCPY    ; MT = root
  scf
  call MSUB4     ; MREM - MT - 1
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
  ld hl,MSQEX    ; one more
  inc (hl)

MSQPACK:
  ld hl,MROOT
  ld de,MVBASE+4*VR
  ldi
  ldi
  ld a,(MSQEX)
  ld c,a
  ld a,(hl)      ; root byte 2
  add a,a        ; drop the hidden bit
  srl c          ; exponent bit 0
  rra            ; goes to bit 7
  ld (de),a
  inc de
  ld a,c         ; exponent bits 7-1
  ld (de),a      ; and sign 0
  ret

; MT = the root, with a zero high byte.

MSQCPY:
  ld hl,MROOT
  ld de,MT
  ld bc,3
  ldir
  xor a
  ld (de),a
  ret

; Shift MQ left one bit, its top bit
; into the bottom of MREM.

MSQIN:
  ld hl,MQ
  ld b,10        ; both of them
  jr MSHL0

; MT = MT * 2.

MTSHL:
  ld hl,MT
  ld b,4

MSHL0:
  or a           ; a 0 comes in

; Shift B bytes at HL left one bit, the
; carry coming in.

MSHL:
  rl (hl)
  inc hl
  djnz MSHL
  ret

; MREM = MREM - MT - carry. Carry out
; is the borrow. A, B, DE and HL
; change.

MSUB4:
  ld hl,MT
  ld de,MREM
  ld b,4

MSUB1:
  ld a,(de)
  sbc a,(hl)
  ld (de),a
  inc hl
  inc de
  djnz MSUB1
  ret

; MREM = MREM + MT.

MADD4:
  ld hl,MT
  ld de,MREM
  ld b,4
  or a

MADD1:
  ld a,(de)
  adc a,(hl)
  ld (de),a
  inc hl
  inc de
  djnz MADD1
  ret

%include "BZEXP.ASM"
