.room:
  ld (PjSyms),hl
  ld hl,(InSlot)
  push hl
  call symAt
  ex de,hl
  ld bc,8
  ldir
  call cDirty
  ld hl,nmNewN
  ld a,(hl)
  inc (hl)
  add a,a
  ld hl,nmNew
  call plusA
  pop de
  ld (hl),e
  inc hl
  ld (hl),d
  ex de,hl
  or a
  ret

; Undo symbol slots made for a refused
; line, in reverse order. Keeps A, sets
; carry.

nmUndo:
  push af
  ld hl,nmNewN
  ld b,(hl)
  ld (hl),0
  inc b
  jr .next

.slot:
  push bc
  ld a,b
  add a,a
  ld hl,nmNew-2
  call plusA
  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl
  call symAt
  ld b,8
  call zeroB
  call cDirty
  ld hl,(PjSyms)
  dec hl
  ld (PjSyms),hl
  pop bc

.next:
  djnz .slot
  pop af
  scf
  ret

; An equate has no colon, so TAS would
; read one of its operations. One that
; is an equate already is private, and
; there .end is no operation. Keeps HL.

noOper:
  push hl
  ld de,AsDefN
  ld hl,FmMnem
  ld b,FMMNN
  call wordId
  ld hl,NoEqu
  ld b,10
  call c,wordId
  jr c,.free
  call intern
  jp c,synErr
  call symAt
  ld de,8
  add hl,de
  ld a,(hl)
  and 3
  cp 2
  jp nz,synErr

.free:
  pop hl
  ret

NoName:          ; ends with bit 7
  DB "IX",200,"IX",204,"IY",200,"IY",204

; TAS's directives. DB is hex, as a
; name.

NoEqu:
  DB "OR",199,"D",211,"D",215,"EQ",213
  DB "EN",196
  DB "ALIG",206,"INCBI",206,"CST",210
  DB "PST",210,"IST",210

; vParse for mnemonic C's immediate, in
; the draft base for absolute values.
; LIVE keeps jump targets in hex.

vImm:
%IF Tbug == 0
  ld a,c
  sub FMJP
  cp 2           ; JP or CALL
  jr c,vParse
  ld a,c
  or 2
  cp 10          ; JR or DJNZ
  jr z,vParse
%ENDIF
vBase:
  ld a,(EdDec)
  or a
  jr z,vParse    ; Hex.
  ld (VDec),a
  call vParse
  push af
  xor a
  ld (VDec),a
  pop af
  ret

; vParse in decimal.

vDecimal:
  ld a,1
  ld (VDec),a
  call vParse
  xor a
  ld (VDec),a
  ret

; Value IX from the text at HL,
; zero-ended: a number, $ for the line's
; address, or a name. The text is
; trimmed in place.

vParse:
  call skipSp
  call strEnd
  call trimEnd
  jp z,synErr
  ld b,a
  call vZero
  ld a,(hl)
  cp '$'
  jr z,.dollar
  cp '%'
  jr z,.binary
  cp $27
  jr z,.char
  cp '-'
  jr z,.minus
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
  ld (ix+0),1
  call skipSp
  ret z
  call vConst    ; NAME+n or NAME-n
  jr .at

.number:
  ld a,(VDec)    ; Hex, or decimal in a
  or a           ; displacement.
  jp z,hexRun
  jp decRun

.dollar:
  ld (ix+0),1    ; as a name, with n of
  ld (ix+5),a    ; $+n or $-n in
  dec b          ; decimal.
  ret z
  inc hl
  call vConst

.at:
  ld (ix+3),l
  ld (ix+4),h
  ret

.binary:
  dec b
  jp z,synErr
  inc hl
  jp binRun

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

; Copy the name at HL to 8 bytes at DE,
; padded with spaces; HL after it. Carry
; if it is longer than 8.

getNm:
  push hl
  ld b,0

.char:
  ld a,(hl)
  call nmChar
  jr c,.end
  inc b
  inc hl
  jr .char

.end:
  ex (sp),hl
  ld a,b
  cp 9
  ccf
  push af        ; length and overflow
  call nc,cpPad
  pop af
  pop hl
  ret

; Strip trailing spaces between HL
; and DE. LineBuf holds 126 bytes,
; so low-byte subtraction suffices.
; Return A length and Z if empty.

trimEnd:
  ld a,e
  sub l
  ret z
  dec de
  ld b,a
  ld a,(de)
  cp ' '
  ld a,b
  ret nz
  xor a
  ld (de),a
  jr trimEnd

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