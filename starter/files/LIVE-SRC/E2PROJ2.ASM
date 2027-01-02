; A value TAS refuses is a range fault
; of its row, sign 2.

xRng:
  ld sp,(XStk)
  ld hl,0
  ld a,2
  ret

; B opcode. Preserve DE and B.

xPop:
  ld a,(XDepth)
  or a
  jp z,xBad
  dec a
  ld (XDepth),a
  dec ix
  dec ix
  dec ix
  ld l,(ix+0)
  ld h,(ix+1)
  ld c,(ix+2)
  ld a,b
  ret

; B 10 complements C:HL, any other
; opcode negates it. Keeps B and DE.

xNeg:
  ld a,h
  cpl
  ld h,a
  ld a,l
  cpl
  ld l,a
  ld a,c
  cpl
  ld c,a
  ld a,b
  cp 10
  ret z
  inc hl
  ld a,h
  or l
  ret nz
  inc c
  ret

; C:HL by (IX+5):DE, magnitudes with the
; sign put back. Opcode 5 in B
; multiplies, 6 divides toward zero and
; 13 gives the remainder, signed as the
; left value. A product past 24 bits is
; refused, as is a zero divisor.

xMul:
  ld a,c
  bit 3,b
  jr nz,.sign
  xor (ix+5)

.sign:
  push af
  bit 7,c
  call nz,xNeg
  ld (ix+0),l
  ld (ix+1),h
  ld (ix+2),c
  ex de,hl
  ld c,(ix+5)
  bit 7,c
  call nz,xNeg
  ld (ix+5),c
  ex de,hl
  ld a,b
  push af
  ld hl,0        ; Work in C:HL.
  ld b,24
  cp 5
  ld a,c
  ld c,h
  jr z,.times
  or d
  or e
  jr z,xRng

.bit:
  call .shl
  adc hl,hl
  rl c
  sbc hl,de      ; C is clear.
  ld a,c
  sbc a,(ix+5)
  jr c,.less
  ld c,a
  inc (ix+0)     ; A quotient bit.
  jr .round

.less:
  add hl,de

.round:
  djnz .bit
  pop af
  cp 6
  jr nz,.signed
  ld l,(ix+0)
  ld h,(ix+1)
  ld c,(ix+2)
  jr .signed

.times:
  add hl,hl
  rl c
  jp c,xRng
  call .shl
  jr nc,.none
  add hl,de
  ld a,c
  adc a,(ix+5)
  jp c,xRng
  ld c,a

.none:
  djnz .times
  pop af

.signed:
  pop af
  rla
  ret nc
  ld b,0         ; Negate.
  jp xNeg

; The left value a bit left, to carry.

.shl:
  sla (ix+0)
  rl (ix+1)
  rl (ix+2)
  ret

xRecon:          ; xWalk already cleared
                 ; A and RcOk.
  ld h,a         ; A is zero after RcOk
  ld l,a
  ld a,(XPass)
  dec a
  jr z,.kept
  ld (PjFlt),hl

.kept:
  call walkZero
  ld a,(XPass)
  dec a
  ld b,a         ; zero on pass 1
  ld (CkVals),a
  jr z,.quick
  call ckReset
  jr .line

.quick:
  ld hl,(PjRefs)
  ld a,h
  or l
  or b
  jp z,.done     ; pass 1, no fields

.line:
  ld hl,(WkLine)
  call spinLine
  call cpLines
  jp nc,.done
  add hl,de      ; WkLine again.
  call lnGet
  jp c,xBad
  ld a,(CkVals)
  or a
  call nz,ckRow
  call xBind
  ld a,(LnFlags)
  and 15
  ld (RcN),a

.ref:
  ld hl,RcN      ; One reference fewer
  ld a,(hl)      ; to do.
  or a
  jp z,.next
  dec (hl)
  ld hl,(WkRef)
  ld de,(PjRefs)
  call cpBad
  push hl
  inc hl
  ld (WkRef),hl
  pop hl
  ld a,(LnFlags)
  and 15
  ld hl,RcN
  sub (hl)
  dec a          ; field within row
  add a,a
  add a,a
  add a,a
  ld e,a
  ld d,0
  ld hl,rowData+4
  add hl,de
  ld e,(hl)      ; The site.
  inc hl
  ld d,0
  push hl
  ld hl,(WkOff)
  add hl,de
  inc h          ; COM origin
  ld (RcSite),hl
  pop hl
  call xField
  jr c,.ref

.value:
  ld h,a         ; H not 0: negative.
  ld a,b
  cp 2
  jr nz,.range
  ld a,h         ; Relative: a target
  or a           ; 0 to 65535, then the
  jr nz,.rng     ; distance.
  ld hl,(RcSite)
  inc hl
  ex de,hl
  or a
  sbc hl,de
  ex de,hl
  ld a,d
  rla
  sbc a,a
  ld h,a

.range:
  ld a,b         ; DE and H against
  dec a          ; the field's range.
  jr nz,.small
  or h
  jr z,.put
  bit 7,d
  jr nz,.put
  jr .rng

.small:
  ld a,h
  or a
  jr z,.pos
  ld a,b
  cp 3
  jr nz,.near
  ld a,(LnFlags)
  and $F0
  jr z,.rng

.near:
  ld a,d
  inc a
  jr nz,.rng
  bit 7,e
  jr nz,.put
  jr .rng

.pos:
  or d
  jr nz,.rng
  ld a,b
  cp 3
  jr z,.put      ; A byte: to 255.
  bit 7,e
  jr z,.put

.rng:
  ld a,2
  dec h          ; sign 1 from xSym
  jr nz,.fault

.undef:
  dec a          ; undefined name

.fault:
  call xFault
  ld de,0

.put:
  ld a,c
  and 1
  ld h,a
  ld a,(RcFlt)
  add a,a
  or h
  cp c
  ld c,a         ; Proposed fault byte.
  push af
  ld a,(PjPend)
  bit 7,a
  jr z,.write
  bit 0,a        ; Allow pending fields.
  jr z,.check
  pop af
  jp .ref

.check:
  pop af
  jr nz,.bad
  ld hl,(RcSite)
  ld a,(hl)
  cp e
  jr nz,.bad
  dec b
  jp nz,.ref
  inc hl
  ld a,(hl)
  cp d
  jp z,.ref

.bad:
  scf
  ret

.write:
  pop af
  ld hl,(RcSite)
  ld (hl),e
  dec b
  jp nz,.ref
  inc hl
  ld (hl),d
  jp .ref

.next:
  xor a          ; The references are
  ld (LnFlags),a    ; counted already.
  ld hl,WkLine   ; WkLine and WkOff.
  call lnStep
  ld a,(CkVals)
  or a
  call nz,ckMark
  jp .line

.done:
  ld a,(CkVals)
  or a
  call nz,ckEnd
  jp c,xBad
  ld hl,PjPend
  bit 7,(hl)
  jr nz,.checked
  ld (hl),0      ; clear pending on
                 ; apply

.checked:
  inc hl         ; RcOk follows PjPend
  ld (hl),1      ; carry already clear
  ret
