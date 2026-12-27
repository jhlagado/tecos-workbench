.last:
  dec e
  ld hl,WRow
  ld a,(hl)
  ld (hl),6
  inc hl
  inc hl
  inc hl
  ld (hl),e
  inc hl
  cp 6           ; one field before,
  jr nz,.fresh
  ld a,(hl)      ; a number, in the
  cp d           ; same kind of field
  jr nz,.fresh
  inc hl
  cp $30         ; A character, style 3,
  ld a,(hl)      ; stays one only in a
  adc a,0        ; byte. Bit 4 is a
                 ; minus.
  and $14
  ret z
  dec hl

.fresh:
  ld (hl),d
  inc hl
  ld (hl),0
  ret

; C the image's byte HL. HL to the next.

wPeek:
  push hl
  ld a,l
  and 127
  push af
  add hl,hl
  ld l,h
  ld h,0
  rl h
  ld de,RenFcb
  ld bc,WIn+128  ; free half of the page
  call recRead
  jp c,wBad
  ld hl,-1
  ld (WHad),hl
  pop af
  ld hl,WIn+128
  add a,l
  ld l,a
  ld c,(hl)
  pop hl
  inc hl
  ret

wNext:
  ld hl,(WLine)
  ld de,(PjLines)
  or a
  sbc hl,de
  jp nc,wBad
  add hl,de
  inc hl
  ld (WLine),hl
  dec hl
  call rowAt
  jp c,wBad
  ld hl,rowData
  ld a,(hl)
  ld (WLen),a
  inc hl
  ld a,(hl)
  ld (WFlags),a
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld (WTag),de
  ret

; Save the current scope and file
; before advancing to the next PC.

wMarkAt:
  ld a,(WSince)
  cp 32
  jr nc,.mark
  ld hl,(WStart)
  ld de,(WLast)
  or a
  sbc hl,de
  ld a,h
  cp 2
  jr c,.advance

.mark:
  ld hl,(WMark)
  ld a,h
  cp WLabels/256
  jp nc,wBad
  ld de,(WPC)
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ex de,hl
  ld hl,(WStart)
  ld (WLast),hl
  ld hl,WStart
  ld bc,3
  ldir
  ld hl,WScope
  ld bc,2
  ldir
  ld hl,WOrdinal
  ld bc,2
  ldir
  ld hl,(WFile)
  ld a,l
  or a
  jp z,wBad
  ld a,(hl)
  ld (de),a
  inc de
  ex de,hl
  ld de,(WLabN)
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ld b,4
  call zeroB
  ld (WMark),hl
  xor a
  ld (WSince),a

.advance:
  ld hl,WSince
  inc (hl)
  ld hl,(WOrdinal)
  inc hl
  ld (WOrdinal),hl
  ld hl,(WPC)
  ld de,(WCount)
  add hl,de
  jp c,wBad
  ld (WPC),hl
  ret

wFinish:
  ld hl,(WKey)
  ld de,$DB00
  or a
  sbc hl,de
  ld de,(rowHead+7)
  or a
  sbc hl,de
  jp nz,wBad
  ld a,(CErr)
  or a
  jp nz,wBad
  ld hl,(WFile)
  ld a,l
  or a
  jp nz,wBad
  ld hl,(WLine)
  ld de,(PjLines)
  sbc hl,de
  jp nz,wBad
  ld hl,(WPC)
  dec h
  ld de,(PjLen)
  sbc hl,de
  jp nz,wBad
  ld hl,(WSize)
  ld (NmRec+20),hl
  ld a,(WBank)
  ld (NmRec+22),a
  jp wPad
