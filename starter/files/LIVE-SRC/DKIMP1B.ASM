.safe:
  cp 8
  jp nc,.rest    ; Not known: the rest
  or a           ; is skipped.
  jr nz,.form
  call sByte     ; A number's style:
  cp 3           ; a character in a
  jr nz,.minus   ; word, $10, sets bit 4
  ld a,(ImFb)    ; and one in a byte,
  rrca           ; $30, does not.
  cpl

.minus:
  bit 4,a
  jr z,.unsigned
  ld (ImText),a

.unsigned:
  cp 1
  jr z,.style
  cp $21
  call nz,rich

.style:
  ld a,(ImFb)    ; and in no field its
  and $70        ; value.
  call z,sWord
  jr .fields

.form:
  cp 5
  jr c,.ref
  cp 7
  jr z,.text
  ld (XFixed),a

; Keep the position of the text count
; relative to this statement, plus
; the length of the expression.

  ld hl,(SPos)
  push hl
  call sCount
  ld (ImExtra),hl
  call xCompile
  pop de
  ld hl,ImFb
  bit 1,(hl)     ; Form 6: a name.
  jr nz,.keep
  inc (hl)       ; 5 with $ is as 6.
  ld a,(XFixed)
  or a
  jr z,.keep
  ld (ImText),a  ; Numbers alone.
  ld hl,(XStart)
  ld (XOut),hl
  jr .nextFld

.keep:
  ex de,hl
  jr .put

.text:
  call sCount
  jr .string

.ref:
  call sRef
  call imName
  push hl
  ld a,(ImFb)
  and 15
  dec a
  ld hl,0
  call nz,sWord
  ld (ImExtra),hl
  pop hl

.put:
  call imRef

.nextFld:
  jp .fields

; Accept a single DB field at offset
; zero covering the entire statement.
; Mixed items keep the byte layout.

.string:
  ld de,(ImCnt)
  or a
  sbc hl,de
  jr nz,.nextFld
  ld a,(ImOff)
  or d           ; one-byte length
  jr nz,.nextFld
  ld a,e
  or a
  jr z,.nextFld
  ld a,(ImK)
  dec a
  jr nz,.nextFld
  ld hl,(SPos)
  ld de,(SEnd)
  sbc hl,de      ; OR above clears C
  jr nz,.nextFld
  ld a,5
  jr .kind

.rest:
  call sSkip

.line:

; Code 0, DB 1, DW 2, no bytes 1. Add 8
; when the source is not the bytes: a
; text, gap or expression.

  ld a,(ImK)
  or a
  jr z,.kind
  cp 3
  jr c,.data
  cp 8
  ld a,1
  jr nc,.kind
  jr .fixed

.data:
  ld b,a
  ld a,(ImText)
  or a
  ld a,b
  jr z,.kind

.fixed:
  or 8

.kind:
  ld (AsKind),a
  ld hl,(ImCnt)
  ld a,h
  or a
  jr z,.last
  ld a,9         ; Over 255 bytes: DB
  ld (AsKind),a  ; lines of 255, with

.long:
  ld de,256
  or a
  sbc hl,de
  add hl,de
  jr c,.last
  push hl
  ld a,255
  call imAdd
  xor a
  ld (AsRefN),a
  ld (AsDefK),a
  ld hl,NONE
  ld (EdDefId),hl
  pop hl
  ld de,255
  or a
  sbc hl,de
  jr .long

.last:
  ld a,l
