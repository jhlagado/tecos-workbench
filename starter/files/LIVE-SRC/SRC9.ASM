keyScan:
  ld hl,LcdKeys
  ld c,TN_KEYS
  call TEC_SVC
  ld hl,LcdKeys
  ld a,(hl)
  and KM_SHIFT+2+KM_FN
  ld c,a         ; The modifiers.
  ld a,(hl)
  and $F8        ; Row 0 less those.
  ld e,0
  ld b,8

.row:
  or a
  jr nz,.bit
  ld a,e
  add a,8
  ld e,a
  inc hl
  dec b
  jr z,.none
  ld a,(hl)
  jr .row

.bit:
  rrca
  jr c,.found
  inc e
  jr .bit

.found:
  ld a,e         ; At least 3: NZ.
  or a
  ret

.none:
  ld a,KNONE
  cp a
  ret

; A, the next key pressed: a key held
; since the last is not pressed again.

keyNext:
  ld hl,FdKey
  ld a,(hl)
  or a
  jr z,.flush
  ld (hl),0
  inc hl
  ld c,(hl)
  ret

.flush:
  call ioFlush

.wait:
  call keyPoll
  jr z,.wait
  ret

; NZ for a new press. Track releases
; too, including during a Find scan.

keyPoll:
  call keyScan
  ld hl,KeyLast
  cp (hl)
  ret z
  ld (hl),a
  cp KNONE
  ret

; A is the number of text cells. Find
; always reserves six for its prompt.

vwWidth:
  ld a,(VwEd)
  cp ED_FIND
  ld a,VWCELLS
  ret z

vwRoom:
  ld a,(VwSource)
  rra
  ld a,19
  ret c
  ld a,VWCELLS
  ret
