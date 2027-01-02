wOpen:
  ld hl,WOut+1
  ld (ExPtr),hl
  ret

; Kind A, no bytes yet.

wBegin:
  call rPut
  xor a
  jp rPut

; The name of slot WTag, defined here. A
; private may come from any scope.

wNamed:
  ld de,(WTag)
  call wDefine
  ld hl,(WTag)
  call wRefOut
  ld a,(WLabId+1)
  rla
  ret nc
  ld a,1
  ld (WCross),a
  ld de,(WTag)
  jp wClash

; As rRef: the reference to slot HL.

wRefOut:
  ex de,hl
  call wNum
  ld (WLabId),hl
  ld a,c
  call rPut
  ld a,b
  jp rPut

; End the record, of all the row's
; bytes, A or none.

wCounted:
  ld a,(WLen)

wCountOf:
  ld (WOut+2),a
  jr wEnded

wClose:
  xor a

wEnded:
  ld l,a
  ld h,0
  ld (WCount),hl
  call wMarkAt
  ld a,(ExPtr)
  sub 128
  ld hl,WOut
  ld (hl),a
  ld b,a
  call wEmit
  ld a,(WOut+1)
  and 31
  call wPlace
  jp wBound

; The row's first bytes, at WCode, from
; the staged image, for fmFind.

wFetch:
  ld hl,NextC
  ld de,RenFcb
  call imOpen
  jp c,wBad
  ld hl,WCode
  ld (LnAddr),hl
  ld de,WCode
  ld hl,(WPC)
  dec h
  ld b,4

.byte:
  push bc
  push de
  call wPeek
  ld a,c
  pop de
  ld (de),a
  inc de
  pop bc
  djnz .byte
  ret

; Every row left is fresh.

wRest:
  call wPeekRow
  ret c
  jp nz,wBad
  call wNewRow
  jr wRest

; The privates by their new numbers,
; each with its value and flags. They
; are read from record WFrom on, in any
; order.

wPrivs:
  ld hl,(WFrom)
  ld (WPRec),hl
  ld hl,(WGlobals)
  ld (WPAt),hl
  ld de,(WNewG)

.next:
  ld hl,(WNext1)
  or a
  sbc hl,de
  ret z
  push de

.find:           ; most are the next one
  ld hl,(WPAt)
  ld de,(WNames)
  or a
  sbc hl,de
  add hl,de
  jr c,.try
  ld hl,(WGlobals)

.try:
  push hl
  inc hl
  ld (WPAt),hl
  dec hl
  call wSlot
  call wOrdAt
  pop bc
  ex de,hl
  ex (sp),hl     ; its slot, for ours
  or a
  sbc hl,de
  add hl,de
  jr z,.found
  ex (sp),hl
  jr .find

.found:
  inc hl
  ex (sp),hl
  push hl
  ld h,b
  ld l,c
  ld de,(WGlobals)
  or a
  sbc hl,de
  ld a,l
  ld b,3

.eighth:         ; eight to a record
  srl h
  rr l
  djnz .eighth
  ld de,(WPRec)
  add hl,de
  ex de,hl
  ld hl,(WFrom)
  scf
  sbc hl,de
  jr z,.have     ; read last
  ld (WFrom),de
  push af
  call wRead
  pop af

.have:
  and 7
  rlca
  rlca
  rlca
  rlca
  ld l,a
  ld h,WIn/256
  pop de
  call wName
  pop de
  jr .next

; The old globals, each with its value
; and flags, read from record WFrom.

wDir:
  ld hl,WIn+128
  ld (WSrc),hl
  ld hl,0

.next:
  ld de,(WGlobals)
  or a
  sbc hl,de
  ret z
  add hl,de
  push hl
  call wSlot
  push de
  ld hl,(WSrc)
  bit 7,l
  jr z,.have
  call wRead
  ld hl,WIn

.have:
  push hl
  ld de,16
  add hl,de
  ld (WSrc),hl
  pop hl
  pop de
  call wName
  pop hl
  inc hl
  jr .next
