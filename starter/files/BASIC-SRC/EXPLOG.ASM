; EXP: n = INT(x*log2(e)+1/2) and r = x
; - n*ln2, with ln2 in two parts and
; the first product exact. e^r is a
; degree-7 series, then n is added to
; its exponent. Above ln of the largest
; f32, or a result exponent of 255, is
; OVERFLOW. Far below, or a result
; exponent of 0, is 0.

FEXP:
  ld hl,MEXPCK   ; overflow test
  call MFRUN     ; VB = x - MAXEXP
  ld a,VB
  call MFTST
  dec a          ; above it?
  jp z,MFOVF
  ld hl,MEXPLO
  call MFRUN     ; VB = x - MINEXP
  ld a,VB
  call MFTST
  inc a          ; below it?
  jp z,MFZERO
  ld hl,MEXPRD   ; reduce x
  call MFRUN     ; VA = n, VC = r
  ld hl,MVBASE+4*VA
  ld de,MN       ; n as a word
  call F32I16    ; MN = n
  ld a,VC
  ld hl,MFEXPT   ; e^r series
  call MFPOLY    ; VR = e^r

; Scale VR by 2^n through its exponent.
; e^r is positive, so the sign stays 0.

  ld hl,MVBASE+4*VR+2
  ld a,(hl)      ; byte 2
  rla            ; exponent bit 0
  inc hl
  ld a,(hl)      ; byte 3
  rla            ; A = exponent
  ld e,a
  ld d,0         ; exponent word
  ld hl,(MN)
  add hl,de      ; plus n

; A biased exponent must be 1 to 254.

  ld a,h         ; high byte
  or a
  jp m,MFZERO    ; below 0: underflow
  jp nz,MFOVF    ; 256 or more
  ld a,l         ; low byte
  or a
  jp z,MFZERO    ; underflow
  inc a          ; 255?
  jp z,MFOVF
  dec a          ; the exponent again
  ld hl,MVBASE+4*VR+2
  srl a          ; exponent bit 0
  ld (MVBASE+4*VR+3),a
  res 7,(hl)     ; goes to byte 2
  ret nc
  set 7,(hl)
  ret

MEXPCK:   DB    OMOV,VB,VX
          DB    OSUB,VB,KMAXEXP
          DB    $FF
MEXPLO:   DB    OMOV,VB,VX
          DB    OSUB,VB,KMINEXP
          DB    $FF
MEXPRD:   DB    OMOV,VA,VX
          DB    OMUL,VA,KLOG2E
          DB    OADD,VA,KHALF
          DB    OFLR,VA,0
          DB    OMOV,VB,VA
          DB    OMUL,VB,KLN2HI
          DB    OMOV,VC,VX
          DB    OSUB,VC,VB
          DB    OMOV,VB,VA
          DB    OMUL,VB,KLN2LO
          DB    OSUB,VC,VB
          DB    $FF

; LOG: x = 2^e * m with m within
; [sqrt(2)/2, sqrt(2)]. With s =
; (m-1)/(m+1), log(m) = 2s(1 + s^2/3 +
; ...), and e*ln2 is added in two
; parts, the small one first. x of 0 or
; less is ILLEGAL QUANTITY. VX becomes
; m.

FLOG:
  ld a,VX        ; the argument
  call MFTST
  dec a          ; positive?
  jp nz,MFIQ     ; zero or negative
  ld hl,MVBASE+2
  ld a,(hl)      ; byte 2
  rla            ; exponent bit 0
  inc hl
  ld a,(hl)      ; byte 3
  rla            ; A = exponent
  ld l,a
  ld h,0
  ld de,-127     ; unbias
  add hl,de      ; e
  ld (MN),hl

; m: x with the biased exponent 127,
; so 1 to 2.

  ld a,$3F       ; exponent bits 7-1
  ld (MVBASE+3),a
  ld hl,MVBASE+2
  set 7,(hl)     ; exponent bit 0
  ld hl,MLOGCK   ; sqrt2 test
  call MFRUN     ; VB = m - sqrt2
  ld a,VB
  call MFTST
  dec a          ; above it?
  jr nz,MLOGM
  ld hl,MVBASE+2
  res 7,(hl)     ; m / 2
  ld hl,(MN)
  inc hl         ; e + 1
  ld (MN),hl

MLOGM:
  ld hl,MLOGS    ; s and s^2
  call MFRUN     ; VS = s, VZ = s^2
  ld a,VZ
  ld hl,MFLOGT   ; the series
  call MFPOLY
  ld hl,MN       ; e as integer
  ld de,MVBASE+4*VB
  call I16F32    ; VB = e
  ld hl,MLOGE    ; add e*ln2
  jp MFRUN       ; VR = s*P + e*ln2

MLOGCK:   DB    OMOV,VB,VX
          DB    OSUB,VB,KSQRT2
          DB    $FF
MLOGS:    DB    OMOV,VA,VX
          DB    OSUB,VA,KONE
          DB    OMOV,VB,VA
          DB    OADD,VB,KTWO
          DB    OMOV,VS,VA
          DB    ODIV,VS,VB
          DB    OMOV,VZ,VS
          DB    OMUL,VZ,VS
          DB    $FF
MLOGE:    DB    OMUL,VR,VS
          DB    OMOV,VC,VB
          DB    OMUL,VC,KLN2LO
          DB    OADD,VR,VC
          DB    OMOV,VC,VB
          DB    OMUL,VC,KLN2HI
          DB    OADD,VR,VC
          DB    $FF

; ATN on |x|, with the sign put back at
; the end. Above 1 it is pi/2 -
; atn(1/x). Above tan(pi/12) it is pi/6
; + atn((x*sqrt3-1)/(x+sqrt3)). What is
; left is at most tan(pi/12), for the
; odd series to degree 13.

FATN:
  ld hl,MVBASE+3
  ld a,(hl)      ; byte 3
  and $80        ; the sign
  ld (MSIGN),a
  res 7,(hl)     ; |x|
  xor a          ; no flags yet
  ld (MFLAG1),a
  ld (MFLAG2),a
  ld hl,MATNC1   ; above 1?
  call MFRUN     ; VB = x - 1
  ld a,VB
  call MFTST
  dec a          ; above 1?
  jr nz,MATN2
  ld a,1         ; pi/2 - VR later
  ld (MFLAG1),a
  ld hl,MATNIN   ; reciprocal
  call MFRUN     ; x = 1/x

MATN2:
  ld hl,MATNC2   ; above tan15?
  call MFRUN     ; VB = x - tan15
  ld a,VB
  call MFTST
  dec a          ; above it?
  jr nz,MATN3
  ld a,1         ; pi/6 + VR later
  ld (MFLAG2),a
  ld hl,MATNRD   ; reduction
  call MFRUN     ; reduce by pi/6

MATN3:
  ld hl,MATNZ    ; x^2
  call MFRUN     ; VZ = x^2
  ld a,VZ
  ld hl,MFATNT   ; the series
  call MFPOLY
  ld hl,MATNX    ; times x
  call MFRUN     ; VR = VR * x

; Undo the reductions, innermost first.

  ld a,(MFLAG2)  ; pi/6 needed?
  or a
  ld hl,MATNP6
  call nz,MFRUN  ; + pi/6
  ld a,(MFLAG1)  ; pi/2 needed?
  or a
  ld hl,MATNP2
  call nz,MFRUN  ; pi/2 - VR
  jp MFSIGNR     ; the sign back

MATNC1:   DB    OMOV,VB,VX
          DB    OSUB,VB,KONE
          DB    $FF
MATNIN:   DB    OMOV,VB,KONE
          DB    ODIV,VB,VX
          DB    OMOV,VX,VB
          DB    $FF
MATNC2:   DB    OMOV,VB,VX
          DB    OSUB,VB,KTAN15
          DB    $FF
MATNRD:   DB    OMOV,VA,VX
          DB    OMUL,VA,KSQRT3
          DB    OSUB,VA,KONE
          DB    OMOV,VB,VX
          DB    OADD,VB,KSQRT3
          DB    ODIV,VA,VB
          DB    OMOV,VX,VA
          DB    $FF
MATNZ:    DB    OMOV,VZ,VX
          DB    OMUL,VZ,VX
          DB    $FF
MATNX:    DB    OMUL,VR,VX
          DB    $FF
MATNP6:   DB    OADD,VR,KPI6
          DB    $FF
MATNP2:   DB    OMOV,VB,KPI2
          DB    OSUB,VB,VR
          DB    OMOV,VR,VB
          DB    $FF

; Flip VR's sign when MSIGN is 80h, and
; leave it when MSIGN is 0. A zero VR
; stays positive.

MFSIGNR:
  ld a,VR        ; the result
  call MFTST
  or a           ; zero?
  ret z          ; stays positive
  ld a,(MSIGN)
  ld hl,MVBASE+4*VR+3
  xor (hl)       ; flip the sign bit
  ld (hl),a
  ret

%include "MATHFN2.ASM"
