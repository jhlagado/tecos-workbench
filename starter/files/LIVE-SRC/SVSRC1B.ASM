wKeyOf:
  ld hl,(WTag)
  ld de,$DB00
  or a
  sbc hl,de
  ret nc
  add hl,de
  push hl
  call wCell
  bit 6,(hl)
  pop hl
  jr z,.none
  call symAt
  ld de,14
  add hl,de
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ret

.none:
  ld hl,0
  ret

; ALIGN's filler must still end at its
; boundary, and an ORG or a filler of
; unknown boundary stay where they were.

wPlaced:
  ld a,(WKind)
  cp 7
  jr z,.fill
  cp 8
  ret nz

.same:
  ld hl,(WPC)
  ld de,(WOld)
  or a
  sbc hl,de
  jp nz,wBad
  ret

.fill:
  ld hl,(WHeadAt)
  inc hl
  ld a,(hl)
  or a           ; a plain number
  jr nz,.same
  inc hl
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld a,d
  or e
  jr z,.same
  push de
  ld hl,(WCount)
  sbc hl,de
  jp nc,wBad     ; more than it needs
  ld hl,(WPC)
  ld de,(WCount)
  add hl,de
  pop de

.mod:
  or a
  sbc hl,de
  jr z,.done
  jr nc,.mod
  jp wBad

.done:
  ret

; What a statement of kind A placed: the
; labels waiting take data, or code.

wPlace:
  ld c,a
  cp 7
  ret nc
  ld hl,(WCount)
  ld a,h
  or l
  ret z
  ld hl,WWaitN
  ld b,(hl)
  ld (hl),0
  ld a,c
  or a
  ret z
  ld hl,WWait
  inc b
  jr .next

.label:
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  push hl
  ex de,hl
  call wCell
  set 7,(hl)
  pop hl

.next:
  djnz .label
  ret

; The label of slot DE goes on the list,
; and waits for its bytes. WPC is past
; them.

wLabel:
  push de
  ld hl,(WLabN)
  ld de,1344
  or a
  sbc hl,de
  jp nc,wBad
  add hl,de
  inc hl
  ld (WLabN),hl
  dec hl
  add hl,hl
  add hl,hl
  ld de,WLabels
  add hl,de
  ex de,hl
  ld hl,(WPC)
  ld bc,(WCount)
  or a
  sbc hl,bc
  ex de,hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ld de,(WLabId)
  ld (hl),e
  inc hl
  ld (hl),d
  bit 7,d
  pop de
  ret nz
  ld hl,WWaitN
  ld a,(hl)
  cp 8
  ret nc         ; no more wait
  inc (hl)
  ld hl,WWait
  add a,a
  ld c,a
  ld b,0
  add hl,bc
  ld (hl),e
  inc hl
  ld (hl),d
  ret

; Write the row read as statements of
; its own. The one read before stays as
; it is in WRow, and its count is kept.

wNewRow:
  ld hl,(WCount)
  push hl
  ld a,1
  ld (WAnew),a
  xor a
  ld (WHeld),a
  call wOpen
  ld a,(WLen)
  or a
  jr nz,.body
  ld hl,(WTag)
  call wCell
  ld a,(hl)
  and 3
  dec a
  jr z,.label
  ld a,(hl)      ; an equate
  and 4          ; its minus, bit 4
  rlca
  rlca
  inc hl
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  push de
  push af
  ld a,$2A
  call wBegin
  call wNamed
  ld de,(WTag)   ; ADD: is a label, but
  call wOther    ; ADD EQU 5 adds
  jr c,.value
  ld de,10
  add hl,de
  bit 0,(hl)
  jp nz,wReads

.value:
  xor a          ; operand 0, a number
  call rPut
  call rPut
  pop af         ; decimal, its minus
  pop hl
  call rStyle
  call wClose
  jr .done

.label:
  ld a,$2B
  call wBegin
  call wNamed
  ld hl,(WLabId)
  bit 7,h
  jr nz,.end
  call wBegins
  ld a,l
  call rPut
  ld a,h
  call rPut

.end:
  call wClose
  ld de,(WTag)
  call wLabel
  jr .done

.body:
  ld hl,rowData+4
  ld de,RefBuf
  ld bc,120
  ldir
  ld a,(WFlags)
  ld c,a
  and 15
  ld (RefN),a
  ld a,c
  and $70
  jr z,.code
  cp $50
  jr z,.text
  call wItems

.done:
%IF Tbug
  call cmNew
%ENDIF
  pop hl
  ld (WCount),hl
  ret

.text:
  ld a,1
  call wBegin
  xor a
  call rPut
  ld a,$37       ; a byte's string
  call rPut
  ld a,(WLen)
  call rPut
  call wCounted
  jr .done

.code:
  call wFetch
  call fmFind
  jp c,wBad
  ld a,(FmLen)
  ld hl,WLen
  cp (hl)
  jp nz,wBad
  xor a
  call wBegin
  call exIns
  call wCounted
  jr .done

; DB or DW: as many items in a record as
; it has room for.

wItems:
  rrca
  rrca
  rrca
  rrca
  ld (ExK),a
  ld c,0

.record:
  ld a,(WLen)
  sub c
  ret z
  push bc
  call wOpen
  ld a,(ExK)
  call wBegin
  pop bc
  ld b,0

.item:
  push bc
  ld a,(ExK)
  dec a
  ld h,$30
  jr z,.byte
  ld h,$10

.byte:
  call exFld
  pop bc
  ld a,(ExK)
  ld d,a
  add a,c
  ld c,a
  ld a,d
  add a,b
  ld b,a
  ld a,(WLen)
  cp c
  jr z,.full
  ld a,(ExPtr)
  cp 246         ; ten bytes at most
  jr c,.item

.full:
  push bc
  ld a,b
  call wCountOf
  pop bc
  jr .record
