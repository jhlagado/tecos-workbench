%include "CLASSES.INC"
Origin    EQU   CB_FLOOR+1*Shift
  ORG Origin
TRAP_IQ   EQU   CB_QTY+2*Shift

; The INT entry, shared by the INT-only
; closure and the integer conversions.
; It uses no static work.

; Floor the f32 at HL in place, as INT
; does. Exponent 0 values, -0 and
; subnormals among them, become +0. An
; exponent 255 value jumps to TRAP_IQ,
; which does not return, before
; anything is written. The four bytes
; must not wrap, and must be clear of
; code and the live stack. IX, IY and
; the alternates are kept. Other
; registers and flags change.

F32FLO:
  push hl        ; the destination
  call FLCALC    ; DEHL = the floor
  pop bc
  jp FLSTORE     ; store it, and return

; The floor calculation and four-byte
; store that F32FLO and the integer
; conversions share. No static work.

; Load the f32 at HL and return its
; floor in DEHL, as an f32. Exponent 0
; gives +0, and exponent 255 jumps to
; TRAP_IQ. Nothing is written. AF, BC
; and HL change. IX, IY and the
; alternates are kept.

FLCALC:
  ld c,(hl)      ; the low word
  inc hl
  ld b,(hl)
  inc hl
  ld e,(hl)      ; the high word
  inc hl
  ld d,(hl)      ; sign and exponent
  ld h,b
  ld l,c         ; DEHL = the value
  ld a,d
  and $7F        ; drop the sign
  add a,a        ; exponent bits 7..1
  bit 7,e        ; exponent bit 0
  jr z,FLEXP
  inc a

FLEXP:
  or a           ; zero or subnormal?
  jr z,FLZERO
  cp $FF         ; infinity or NaN?
  jp z,TRAP_IQ
  cp 150         ; 2^23 or more is
  ret nc         ; already whole
  cp 127         ; below 1 in size?
  jr c,FLSMALL
  ld c,a
  ld a,150
  sub c
  ld c,a         ; fraction bits, 1..23
  push af        ; kept for the way back
  ld a,d
  and $80        ; B7 the sign, B0 set
  ld b,a         ; by any 1 bit lost

; Shift the fraction bits out of the
; whole word, the sign and exponent
; going down with it.

FLRIGHT:
  srl d
  rr e
  rr h
  rr l           ; CF = the bit dropped
  jr nc,FLNEXT
  set 0,b        ; it had a fraction

FLNEXT:
  dec c
  jr nz,FLRIGHT
  pop af         ; the fraction width,
  ld c,a         ; to shift back up

; A positive value, or a whole negative
; one, just loses its fraction. A
; negative one with a fraction floors
; one further from zero. A carry out of
; the significand moves into the
; exponent, as it must when the size
; reaches a power of two.

  bit 7,b        ; positive?
  jr z,FLLEFT
  bit 0,b        ; or whole?
  jr z,FLLEFT
  inc hl         ; one more in size
  ld a,h
  or l
  jr nz,FLLEFT
  inc de         ; the carry

FLLEFT:
  add hl,hl      ; back into place, the
  rl e           ; fraction bits now 0
  rl d
  dec c
  jr nz,FLLEFT
  ret

FLSMALL:
  bit 7,d        ; between -1 and 0?
  jr z,FLZERO    ; 0 to 1 floors to 0
  ld de,$BF80    ; -1
  ld hl,0
  ret

FLZERO:
  ld de,0        ; +0
  ld hl,0
  ret

; Store DEHL at BC, low byte first. BC
; ends at the last byte, and A holds D.
; Callers make every check before this,
; so a failure never leaves part of a
; result. DE, HL, IX, IY and the
; alternates are kept.

FLSTORE:
  ld a,l
  ld (bc),a      ; byte 0, the lowest
  inc bc
  ld a,h
  ld (bc),a      ; byte 1
  inc bc
  ld a,e
  ld (bc),a      ; byte 2
  inc bc
  ld a,d
  ld (bc),a      ; sign and exponent
  ret

ModEnd:
Exports:
  DB "XFloor EQU ",0
  DW F32FLO
  DB "ZIF EQU ",0
  DW ModEnd-Origin
  DB "XCalc EQU ",0
  DW FLCALC
  DB "XStore EQU ",0
  DW FLSTORE
  DW $-Exports
  DB $FE
