.trim:
  ex de,hl
  or a
  sbc hl,de
  add hl,de
  ex de,hl
  jp z,synErr    ; Empty.
  dec de
  ld a,(de)
  cp ' '
  jr nz,.trimmed
  xor a
  ld (de),a
  jr .trim

.trimmed:
  inc de
  push hl
  ex de,hl
  pop de
  or a
  sbc hl,de
  ld b,l         ; The length.
  ex de,hl
  call vZero
  ld a,(hl)
  cp '$'
  jr z,.dollar
  cp '%'
  jr z,.binary
  cp $27
  jr z,.char
  cp '-'
  jp z,.minus
  call hexAll
  jr z,.number
  ld a,(hl)

.name:
  call nmStart
  jp c,synErr
  push hl
  push ix
  pop hl
  ld de,5
  add hl,de
  ex de,hl
  pop hl
  call getNm
  jp c,synErr
  ld a,(hl)
  or a
  jp nz,synErr
  ld (ix+0),1
  ret

.number:
  ld a,(VDec)    ; Hex, or decimal in a
  or a           ; displacement.
  jr z,hexRun
  jp decRun

.dollar:
  dec b
  jr nz,.dist
  ld hl,(AsAddr)    ; The line's
                    ; address.
  jr .at

.dist:
  inc hl         ; $+n or $-n, n in
  ld a,(hl)      ; decimal.
  ld c,a
  dec b
  jp z,synErr
  cp '+'
  jr z,.sign
  cp '-'
  jp nz,synErr

.sign:
  inc hl
  push bc
  call decRun
  pop bc
  ld a,(ix+2)
  or a
  jp nz,rngErr
  ld e,(ix+3)
  ld d,(ix+4)
  ld hl,(AsAddr)
  ld a,c
  cp '-'
  jr z,.less
  add hl,de
  jr .at

.less:
  or a
  sbc hl,de

.at:
  ld (ix+3),l
  ld (ix+4),h
  ret

.binary:
  dec b
  jp z,synErr
  inc hl
  jr binRun

.char:
  ld a,b
  cp 3
  jp nz,synErr
  inc hl
  ld e,(hl)
  inc hl
  ld a,(hl)
  cp $27
  jp nz,synErr
  ld (ix+3),e
  ret

.minus:
  dec b
  jp z,synErr
  inc hl
  ld (ix+1),1
  jr .number

; Z if the B characters at HL are hex
; digits. Keeps BC and HL.

hexAll:
  push bc
  push hl

.each:
  ld a,(hl)
  call hexVal
  jr c,.no
  inc hl
  djnz .each
  xor a
  jr .out

.no:
  or 1

.out:
  pop hl
  pop bc
  ret

; B digits at HL to value IX's number.

hexRun:
  ld c,16
  jr digRun

binRun:
  ld c,2
  jr digRun

decRun:
  ld c,10

digRun:
  ex de,hl
  ld hl,0

.next:
  ld a,(de)
  call hexVal
  jp c,synErr    ; Not a digit, or not
  cp c           ; one in this base.
  jp nc,synErr
  push de
  call mulAdd
  pop de
  inc de
  djnz .next
  ld (ix+3),l
  ld (ix+4),h
  ret

; HL = HL times C, plus A. An overflow
; marks value IX too big. Keeps BC.

mulAdd:
  push bc
  push af
  ex de,hl       ; DE times C, a bit at
  ld hl,0        ; a time from the top.
  ld b,8

.bit:
  add hl,hl
  call c,setBig
  rl c
  jr nc,.next
  add hl,de
  call c,setBig

.next:
  djnz .bit
  pop af
  pop bc
  add a,l
  ld l,a
  ret nc
  inc h
  ret nz

setBig:
  ld (ix+2),1
  ret

; Digit A's value; carry if not one.

hexVal:
  sub '0'
  ret c
  cp 10
  ccf
  ret nc
  sub 'A'-'0'
  ret c
  cp 6
  ccf
  ret c
  add a,10
  ret

; Value IX to the number 0.

vZero:
  push af
  push bc
  push hl
  push ix
  pop hl
  ld b,5
  call zeroB
  pop hl
  pop bc
  pop af
  ret

; Copy the name at HL to 8 bytes at DE,
; padded with spaces; HL after it. Carry
; if it is longer than 8.

getNm:
  push de
  ld b,8
  ld a,' '

.pad:
  ld (de),a
  inc de
  djnz .pad
  pop de

.char:
  ld a,(hl)
  call nmChar
  jr c,.end
  ld a,b
  cp 8
  jr nc,.over
  ld a,(hl)
  ld (de),a
  inc de

.over:
  inc b
  inc hl
  jr .char

.end:
  ld a,b
  cp 9
  ccf
  ret

; NC if A may be in a name, or (nmStart)
; begin one.

nmChar:
  cp '0'
  ret c
  cp '9'+1
  ccf
  ret nc

nmStart:
  cp '_'
  ret z
  cp 'A'
  ret c
  cp 'Z'+1
  ccf
  ret

; DE at the zero that ends the text at
; HL.

strEnd:
  push hl

.find:
  ld a,(hl)
  or a
  jr z,.end
  inc hl
  jr .find

.end:
  ex de,hl
  pop hl
  ret
