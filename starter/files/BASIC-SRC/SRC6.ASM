prSub:
  call strTop
  call comma
  push bc
  rst $08        ; DE = the count
  call numWord   ; a number
  call chkByte
  pop bc
  ld c,1         ; one count so far
  ld a,(hl)
  cp ','         ; a second?
  jr nz,prsOne
  ld a,b
  cp $CA         ; only MID$ has one
  jp nz,synErr
  inc hl
  push bc
  rst $08        ; DE = the length
  call numWord   ; a number
  call chkByte
  pop bc
  inc c          ; two counts

prsOne:
  call close
  push hl
  push bc
  ld a,b
  sub $C8        ; 0, 1 or 2
  cp 2           ; MID$?
  jr nz,prsOp
  ld a,c
  cp 2           ; with a length: 2
  ld a,2
  jr z,prsOp
  inc a          ; without: 3

prsOp:
  push af
  ld hl,(RT_CTX+8)
  ld de,-5       ; back a slot
  add hl,de
  dec c          ; one count?
  jr z,prsStr
  add hl,de      ; past two slots

prsStr:
  add hl,de      ; the string's slot
  inc hl         ; its payload
  ld d,h         ; DE = HL
  ld e,l
  inc de         ; the next payload
  inc de         ; five bytes on
  inc de
  inc de
  inc de
  pop af         ; the operation
  push hl
  call ST_SUB    ; the result there
  pop de         ; the string's
  pop bc
  dec c          ; two counts?
  call nz,dropSlot
  rst $20        ; the counts freed
  pop hl
  ret

; STRING$(count, character): the count a
; checked byte, the character one too
; or a string. ST_SUB's neighbour
; ST_STG makes it in the count's slot.

prStg:
  inc hl         ; past STRING$
  call openP
  rst $08        ; DE = the count
  call numWord   ; a number
  call chkByte   ; 0 to 255
  call comma
  push de        ; the count's slot
  rst $08        ; DE = the character
  call numTag
  or a           ; a number?
  push af
  call z,chkByte
  call close
  pop af         ; its tag
  pop bc         ; the count's slot
  push hl
  ld h,b
  ld l,c         ; HL = the count
  call ST_STG    ; A 0 number, 1 text
  rst $20        ; the character
  pop hl
  jp tagStr

; INKEY$: the next key, or "".

prKey:
  inc hl         ; past INKEY$
  call newStr    ; DE = the slot
  push hl
  call ST_KEY
  pop hl
  ret

; Make the number in the slot at DE a
; checked byte: a word as it is, an f32
; by F32I16 in place, then ILLEGAL
; QUANTITY unless its high
; byte is 0, as BAZC's code does. DE
; and HL survive.

chkByte:
  dec de
  ld a,(de)      ; its tag
  inc de
  cp 2           ; a word already?
  jr z,chkWord
  push hl
  push de
  ld h,d
  ld l,e         ; in place
  call F32I16
  pop de
  pop hl

chkWord:
  inc de
  ld a,(de)      ; the high byte
  dec de
  or a           ; above 255?
  ret z
  jp QHOOK       ; ILLEGAL QUANTITY

; Take a new slot, a number's or with
; newStr a string's: DE = its payload,
; context word 8 past it. Too many is
; OUT OF MEMORY. Only AF and DE change.

newNum:
  xor a          ; tag 0
  jr newSlot

newStr:
  ld a,1         ; tag 1
  jr newSlot

newWord:
  ld a,2         ; tag 2, a word

; Take a new slot tagged A.

newSlot:
  push hl
  ld hl,(RT_CTX+8)
  ld de,VStkEnd
  ld d,a
  ld a,l
  cp e
  jp z,outMem
  ld (hl),d
  ld a,d
  ld (LastTag),a
  inc hl
  ld d,h
  ld e,l
  inc hl
  inc hl
  inc hl
  inc hl
  ld (RT_CTX+8),hl
  pop hl
  ret

; HL = the f32 or integer cell of slot
; A, or with strCell the string cell.
; Only AF and HL change.

varCell:
  push de
  ld l,a         ; the slot
  ld h,0
  add hl,hl      ; times four
  add hl,hl
  ld de,(VarBase)
  add hl,de      ; its cell
  pop de
  ret

strCell:
  push de
  ld l,a         ; the slot
  ld h,0
  ld d,h
  ld e,l
  add hl,hl      ; times three
  add hl,de
  ld de,(StrBase)
  add hl,de      ; its cell
  pop de
  ret

; Free the top slot. Only AF and DE
; change.

dropSlot:
  ld de,(RT_CTX+8)
  push hl
  ld hl,-5       ; back five bytes
  add hl,de
  ld (RT_CTX+8),hl
  pop hl
  ret

; The priorities of + - * / ^ AND and
; OR, AAh to B0h.

OpPri:    DB    119,119,123,123
          DB    127,80,70
