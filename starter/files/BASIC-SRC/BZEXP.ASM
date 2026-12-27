; EXP: n = INT(x*log2(e)+1/2) and r = x
; - n*ln2, with ln2 in two parts and
; the first product exact. e^r is a
; degree-7 series, then n is added to
; its exponent. Above ln of the largest
; f32, or a result exponent of 255, is
; OVERFLOW. Far below, or a result
; exponent of 0, is 0.

mfExp:
  rst $10        ; VB = x - MAXEXP
          DB    mMov+VB,VX
          DB    mEnd+mSub+VB,KMAXEXP
  dec a          ; above it?
  jp z,MFOVF
  rst $10        ; VB = x - MINEXP
          DB    mMov+VB,VX
          DB    mEnd+mSub+VB,KMINEXP
  jp m,MFZERO    ; below it
  rst $10        ; VA = n, VZ = r
          DB    mMov+VA,VX
          DB    mMul+VA,KLOG2E
          DB    mAdd+VA,KHALF
          DB    mFlr+VA,0
          DB    mMov+VB,VA
          DB    mMul+VB,KLN2HI
          DB    mMov+VZ,VX
          DB    mSub+VZ,VB
          DB    mMov+VB,VA
          DB    mMul+VB,KLN2LO
          DB    mEnd+mSub+VZ,VB
  ld hl,MVBASE+4*VA
  ld de,MN
  call F32I16    ; MN = n
  call MFPOLY    ; VR = e^r
          DB    7
          DB    $01,$0D,$50,$39
          DB    $61,$0B,$B6,$3A
          DB    $89,$88,$08,$3C
          DB    $AB,$AA,$2A,$3D
          DB    $AB,$AA,$2A,$3E
          DB    $00,$00,$00,$3F
          DB    $00,$00,$80,$3F
          DB    $00,$00,$80,$3F

; Scale VR by 2^n through its exponent.
; e^r is positive, so the sign stays 0.

  ld hl,MVBASE+4*VR+2
  ld a,(hl)      ; byte 2
  rla            ; exponent bit 0
  inc hl
  ld a,(hl)      ; byte 3
  rla            ; A = exponent
  ld e,a
  ld d,0
  ld hl,(MN)
  add hl,de      ; plus n

; A biased exponent must be 1 to 254.

  ld a,h
  or a
  jp m,MFZERO    ; below 0: underflow
  jp nz,MFOVF    ; 256 or more
  ld a,l
  or a
  jp z,MFZERO    ; underflow
  inc a          ; 255?
  jp z,MFOVF
  dec a
  ld hl,MVBASE+4*VR+2
  sla (hl)
  srl a          ; exponent bit 0
  rr (hl)        ; goes to byte 2
  inc hl
  ld (hl),a
  ret

; LOG: x = 2^e * m with m within
; [sqrt(2)/2, sqrt(2)]. With s =
; (m-1)/(m+1), log(m) = 2s(1 + s^2/3 +
; ...), and e*ln2 is added in two
; parts, the small one first. x of 0 or
; less is ILLEGAL QUANTITY. VX becomes
; m, first with the biased exponent 127
; and so 1 to 2.

FLOG:
  ld a,VX
  call MFTST
  dec a          ; positive?
  jp nz,MFIQ     ; zero or negative
  ld hl,MVBASE+2
  ld a,(hl)      ; byte 2
  rla            ; exponent bit 0
  set 7,(hl)
  inc hl
  ld a,(hl)      ; byte 3
  rla            ; A = exponent
  ld (hl),$3F
  ld l,a
  ld h,0
  ld de,-127     ; unbias
  add hl,de      ; e
  ld (MN),hl
  rst $10        ; VB = m - sqrt2
          DB    mMov+VB,VX
          DB    mEnd+mSub+VB,KSQRT2
  dec a          ; above it?
  jr nz,MLOGM
  ld hl,MVBASE+2
  res 7,(hl)     ; m / 2
  ld hl,(MN)
  inc hl         ; e + 1
  ld (MN),hl

MLOGM:
  rst $10        ; VS = s, VZ = s^2
          DB    mMov+VA,VX
          DB    mSub+VA,KONE
          DB    mMov+VB,VA
          DB    mAdd+VB,KTWO
          DB    mMov+VS,VA
          DB    mDiv+VS,VB
          DB    mMov+VZ,VS
          DB    mEnd+mMul+VZ,VS

; In s^2: 2/11 down to 2/3, then 2.

  call MFPOLY
          DB    5
          DB    $8C,$2E,$3A,$3E
          DB    $39,$8E,$63,$3E
          DB    $25,$49,$92,$3E
          DB    $CD,$CC,$CC,$3E
          DB    $AB,$AA,$2A,$3F
          DB    $00,$00,$00,$40
  ld hl,MN       ; e as integer
  ld de,MVBASE+4*VB
  call I16F32    ; VB = e
  rst $10        ; VR = s*P + e*ln2
          DB    mMul+VR,VS
          DB    mMov+VC,VB
          DB    mMul+VC,KLN2LO
          DB    mAdd+VR,VC
          DB    mMov+VC,VB
          DB    mMul+VC,KLN2HI
          DB    mEnd+mAdd+VR,VC
  ret

; ATN on |x|, with the sign put back at
; the end. Above 1 it is pi/2 -
; atn(1/x). Above tan(pi/12) it is pi/6
; + atn((x*sqrt3-1)/(x+sqrt3)). What is
; left is at most tan(pi/12), for the
; odd series to degree 13. The stack
; holds the two reductions, Z if made.

FATN:
  ld hl,MVBASE+3
  ld a,(hl)      ; byte 3
  and $80        ; the sign
  ld (MSIGN),a
  res 7,(hl)     ; |x|
  rst $10        ; VB = x - 1
          DB    mMov+VB,VX
          DB    mEnd+mSub+VB,KONE
  dec a          ; above 1?
  push af
  call z,MFRECIP ; x = 1/x
  rst $10        ; VB = x - tan15
          DB    mMov+VB,VX
          DB    mEnd+mSub+VB,KTAN15
  dec a          ; above it?
  push af
  jr nz,MATN3
  rst $10        ; reduce by pi/6
          DB    mMov+VA,VX
          DB    mMul+VA,KSQRT3
          DB    mSub+VA,KONE
          DB    mMov+VB,VX
          DB    mAdd+VB,KSQRT3
          DB    mDiv+VA,VB
          DB    mEnd+mMov+VX,VA

; In x^2: 1/13, -1/11 and so on down to
; 1.

MATN3:
  call MFSQUX    ; VZ = x^2
  call MFPOLY
          DB    6
          DB    $D9,$89,$9D,$3D
          DB    $8C,$2E,$BA,$BD
          DB    $39,$8E,$E3,$3D
          DB    $25,$49,$12,$BE
          DB    $CD,$CC,$4C,$3E
          DB    $AB,$AA,$AA,$BE
          DB    $00,$00,$80,$3F
  rst $10        ; VR = VR * x
          DB    mEnd+mMul+VR,VX

; Undo the reductions, innermost first.

  pop af
  jr nz,MATN4
  rst $10        ; + pi/6
          DB    mEnd+mAdd+VR,KPI6

MATN4:
  pop af
  jr nz,MFSIGNR
  rst $10        ; pi/2 - VR
          DB    mMov+VB,KPI2
          DB    mSub+VB,VR
          DB    mEnd+mMov+VR,VB
  jr MFSIGNR     ; the sign back

; VX = 1/VX.

MFRECIP:
  rst $10
          DB    mMov+VB,KONE
          DB    mDiv+VB,VX
          DB    mEnd+mMov+VX,VB
  ret

; TAN is sin r / cos r in an even
; quadrant and -cos r / sin r in an odd
; one.

FTAN:
  call MTRED     ; VX = r, A = q
  push af        ; the quadrant
  call MTSINR    ; VR = sin r
  rst $10        ; VY = sin r
          DB    mEnd+mMov+VY,VR
  call MTCOS     ; VR = cos r
  pop af
  rra            ; even?
  jr c,MTODD
  rst $10        ; sin r / cos r
          DB    mMov+VB,VY
          DB    mDiv+VB,VR
          DB    mEnd+mMov+VR,VB
  ret

MTODD:
  rst $10        ; cos r / sin r
          DB    mEnd+mDiv+VR,VY
  jr MFNEG

; SIN, COS and TAN: k = INT(x*2/pi+1/2)
; and r = x - k*pi/2, with pi/2 in three
; parts. The first two products are
; exact for |k| below 4096, about 6,400
; in x, the range the 4 ULP accuracy
; rests on. Beyond it r can stay large,
; so it is reduced again, up to eight
; passes in all, to keep the series in
; range. k mod 4 picks the series and
; its sign: cos x is sin(x+pi/2).

FSIN:
  call MTRED     ; VX = r, A = q
  jr MTSIN

FCOS:
  call MTRED
  inc a          ; a quarter turn on

; Quadrant q: sin r, cos r, -sin r and
; -cos r. Bit 0 picks the series and
; bit 1 the sign. A fifth quadrant from
; COS's step is the first again.

MTSIN:
  push af        ; the quadrant
  rra            ; odd: the cosine
  call c,MTCOS
  pop af
  push af
  rra            ; even: the sine
  call nc,MTSINR
  pop af
  and 2          ; the second half?
  ret z

MFNEG:
  ld a,$80
  ld (MSIGN),a

; Flip VR's sign when MSIGN is 80h, and
; leave it when MSIGN is 0. A zero VR
; stays positive.

MFSIGNR:
  ld a,VR
  call MFTST
  ret z
  ld a,(MSIGN)
  ld hl,MVBASE+4*VR+3
  xor (hl)
  ld (hl),a
  ret

; Reduce VX: VX = r and A = k mod 4,
; the quadrants of every pass added.

MTRED:
  ld hl,8*256    ; at most 8 passes
  ld (MQSUM),hl  ; and MPASS

; VS = k - INT(k/4)*4, 0 to 3 even for
; a negative k.

MTRLOOP:
  rst $10        ; VC = r, VS = k mod 4
          DB    mMov+VA,VX
          DB    mMul+VA,KTWOOPI
          DB    mAdd+VA,KHALF
          DB    mFlr+VA,0
          DB    mMov+VC,VX
          DB    mMov+VB,VA
          DB    mMul+VB,KP1
          DB    mSub+VC,VB
          DB    mMov+VB,VA
          DB    mMul+VB,KP2
          DB    mSub+VC,VB
          DB    mMov+VB,VA
          DB    mMul+VB,KP3
          DB    mSub+VC,VB
          DB    mMov+VB,VA
          DB    mMul+VB,KQUART
          DB    mFlr+VB,0
          DB    mMul+VB,KFOUR
          DB    mMov+VS,VA
          DB    mEnd+mSub+VS,VB
  ld hl,MVBASE+4*VS
  ld de,MN
  call F32I16    ; MN = k mod 4
  ld a,(MN)
  ld hl,MQSUM
  add a,(hl)     ; quadrants add up
  ld (hl),a

; Past the exact range the residual can
; still be large: reduce it again, so
; the series always sees a small r and
; results stay bounded.

  rst $10        ; x = r
          DB    mMov+VX,VC
          DB    mEnd+mMov+VB,VC
  ld hl,MVBASE+4*VB+3
  res 7,(hl)     ; |r|
  rst $10        ; |r| - 0.786
          DB    mEnd+mSub+VB,KPI4M
  dec a          ; above pi/4?
  jr nz,MTRDONE
  ld hl,MPASS
  dec (hl)       ; passes left?
  jr nz,MTRLOOP

MTRDONE:
  ld a,(MQSUM)
  and 3          ; 0 to 3
  ret

; VR = sin r = r * P(r^2) with r in VX,
; from 1/9! down to 1.

MTSINR:
  call MFSQUX
  call MFPOLY
          DB    4
          DB    $1D,$EF,$38,$36
          DB    $01,$0D,$50,$B9
          DB    $89,$88,$08,$3C
          DB    $AB,$AA,$2A,$BE
          DB    $00,$00,$80,$3F
  rst $10        ; VR = VR * r
          DB    mEnd+mMul+VR,VX
  ret

; VR = cos r, from -1/10! down to 1.

MTCOS:
  call MFSQUX
  call MFPOLY
          DB    5
          DB    $7E,$F2,$93,$B4
          DB    $01,$0D,$D0,$37
          DB    $61,$0B,$B6,$BA
          DB    $AB,$AA,$2A,$3D
          DB    $00,$00,$00,$BF
          DB    $00,$00,$80,$3F
  ret

; VZ = VX * VX.

MFSQUX:
  rst $10
          DB    mMov+VZ,VX
          DB    mEnd+mMul+VZ,VX
  ret

; x^y. A whole y up to 64 in size
; multiplies by repeated squaring, on
; 1/x for a negative y, so 0^0 is 1
; and 0^-1 is DIVISION BY ZERO from the
; divide. Otherwise it is
; EXP(y*LOG(|x|)), negated for a
; negative x and an odd whole y. A
; negative x with a fractional y is
; ILLEGAL QUANTITY. On that path 0^y is
; 0, or DIVISION BY ZERO for y below 0.

FPOW:
  xor a          ; positive so far
  ld (MSIGN),a
  rst $10        ; VB = INT(y) - y
          DB    mMov+VB,VY
          DB    mFlr+VB,0
          DB    mEnd+mSub+VB,VY
  jr nz,MPWFR    ; not whole

; Powers of two stay exact under
; squaring. Avoid LOG and EXP even
; for large integral powers. A zero
; base follows the same path, with
; DIVISION BY ZERO for negative y.

  ld hl,(MVBASE)
  ld a,(MVBASE+2)
  and $7F        ; omit exponent bit
  or h
  or l
  jr z,MPWWHOLE
  rst $10        ; VB = y
          DB    mEnd+mMov+VB,VY
  ld hl,MVBASE+4*VB+3
  res 7,(hl)     ; |y|
  rst $10        ; |y| - 64
          DB    mEnd+mSub+VB,K64
  dec a
  jr z,MPWLRG    ; above 64

MPWWHOLE:
  ld a,VY
  call MFTST
  jp p,MPWPOS
  call MFRECIP   ; x = 1/x
  ld hl,MVBASE+4*VY+3
  res 7,(hl)     ; |y|

MPWPOS:
  rst $10        ; VR = 1
          DB    mEnd+mMov+VR,KONE

; Square and multiply on y as f32: each
; pass halves it, exactly, and tests the
; bit it drops, so any whole y works.
; The last bit skips the squaring, which
; could overflow for nothing. VA is
; INT(y/2) and VB is VA*2 - y, which is
; -1 when y is odd.

  ld a,VY
  call MFTST
  ret z

MPWLOOP:
  rst $10        ; VB = the low bit
          DB    mMov+VA,VY
          DB    mMul+VA,KHALF
          DB    mFlr+VA,0
          DB    mMov+VB,VA
          DB    mMul+VB,KTWO
          DB    mEnd+mSub+VB,VY
  jr z,MPWEVEN
  rst $10        ; VR = VR * x
          DB    mEnd+mMul+VR,VX

MPWEVEN:
  rst $10        ; y halved
          DB    mEnd+mMov+VY,VA
  ret z          ; no bits left
  rst $10        ; x = x * x
          DB    mEnd+mMul+VX,VX
  jr MPWLOOP

; A whole y above 64: EXP(y*LOG(|x|)),
; as repeated squaring would lose
; accuracy. A negative x with
; an odd y gives a negative result.

MPWLRG:
  ld a,VX
  call MFTST
  jp p,MPWLOG
  rst $10        ; VB = INT(y/2)*2 - y
          DB    mMov+VB,VY
          DB    mMul+VB,KHALF
          DB    mFlr+VB,0
          DB    mMul+VB,KTWO
          DB    mEnd+mSub+VB,VY
  jr z,MPWABS    ; even
  ld a,$80       ; odd: negate it
  ld (MSIGN),a

MPWABS:
  ld hl,MVBASE+3
  res 7,(hl)     ; |x|

; Here x is negative only for a y that
; is not whole.

MPWFR:
MPWLOG:
  ld a,VX
  call MFTST
  jp m,MFIQ
  jr nz,MPWGO
  ld a,VY
  call MFTST
  jp m,MFDIV0    ; 0^negative

; VR = 0, the profile's one zero, with
; a clear sign.

MFZERO:
  ld hl,MVBASE+4*VR
  ld b,4
  jp edZero

MPWGO:
  call FLOG      ; VR = log x
  rst $10        ; VX = y * log x
          DB    mMul+VR,VY
          DB    mEnd+mMov+VX,VR
  call mfExp     ; e^that
  jp MFSIGNR     ; apply the sign

MFIQ      EQU   QHOOK
MFOVF     EQU   OHOOK
MFDIV0    EQU   DHOOK
MFTAB:    DW    FSQR,MFIQ,FLOG,mfExp
          DW    FCOS,FSIN,FTAN,FATN

; The constants in cell-number order,
; KONE to K64. KLN2HI, KP1 and KP2
; have short mantissas, so a product
; with a small whole number is exact.

MVCONST:
MVSKIP    EQU   MVCONST-32-MVBASE
          DB    $00,$00,$80,$3F
          DB    $00,$00,$00,$3F
          DB    $00,$00,$00,$40
          DB    $3B,$AA,$B8,$3F
          DB    $00,$80,$31,$3F
          DB    $83,$80,$5E,$B9
          DB    $F3,$04,$B5,$3F
          DB    $A3,$30,$89,$3E
          DB    $D7,$B3,$DD,$3F
          DB    $92,$0A,$06,$3F
          DB    $DB,$0F,$C9,$3F
          DB    $83,$F9,$22,$3F
          DB    $00,$00,$80,$3E
          DB    $00,$00,$80,$40
          DB    $17,$72,$B1,$42
          DB    $AA,$F1,$CF,$C2
          DB    $00,$00,$C9,$3F
          DB    $00,$B0,$FD,$39
          DB    $2E,$BD,$3B,$B3
          DB    $4C,$37,$49,$3F
          DB    $00,$00,$80,$42
