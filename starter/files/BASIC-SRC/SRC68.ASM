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