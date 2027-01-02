; A, the character of key B with the
; modifiers C, or carry if it has none.

keyAsc:

; Both callers have dispatched Ctrl
; and Fn already. Only Shift remains.

  ld d,c
  ld e,b
  ld c,TN_ASCII
  jp TEC_SVC

; From putc, with HL pushed: A into the
; open row. The first LcdSkip characters
; are dropped, as scrolled off; one past
; the last cell sets LcdClip and puts
; an arrow in the last. Keeps all.

lcdPut:

; A row, message or draft spans at
; most 80 bytes. The first matching
; low byte is the end, even over a
; page boundary. HL is saved by putc.

  push af
  ld hl,LcdSkip
  ld a,(hl)
  or a
  jr z,.put
  dec (hl)
  jr .done

.put:
  ld hl,(LcdOut)
  ld a,(LcdEnd)
  cp l
  jr z,.clip
  pop af
  ld (hl),a
  inc hl
  ld (LcdOut),hl
  pop hl
  ret

.clip:
  dec hl
CutCell   EQU   $+1
  ld (hl),CUTCH
  ld a,1
  ld (LcdClip),a

.done:
  pop af
  pop hl
  ret

; A, the lowest key held other than
; Shift, Ctrl and Fn, or KNONE with Z; C
; those three held.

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

keyFree:
  xor a
  ld (FdKey),a   ; drop queued Find key

.wait:
  call keyPoll
  cp KNONE
  jr nz,.wait
  ret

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
%IF Tbug
  sub ED_FIND
  jr z,vwNarrow
%ELSE
  cp ED_FIND
  ld a,VWCELLS
  ret z
%ENDIF

vwRoom:
  ld a,(VwSource)
%IF Tbug

vwNarrow:
%ENDIF
  rra
%IF Tbug
  ld a,(VdRoom)
%ELSE
  ld a,19
%ENDIF
  ret c
%IF Tbug
  sub 5
%ELSE
  ld a,VWCELLS
%ENDIF
  ret
