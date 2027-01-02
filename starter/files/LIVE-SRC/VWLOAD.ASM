; A fresh session has no target end.
; Restore the contiguous top and
; selection words only on a return.

vwLoad:
  call coKeep

; pjLoad already matched the end
; against 0100h plus the image size.

  ld hl,0
  ld (SESSION+100),hl
  ld a,(VwSource)
  rla            ; A first visit?
  jr c,.fresh
  ld hl,(VwSaved+2)
  call cpLines
  jr c,.check
  jr nz,.fresh

.check:
  add hl,de      ; undo cpLines
  ld de,(VwSaved)
  or a
  sbc hl,de
%IF Tbug
  ld a,h
  or a
%ELSE
  ld a,l
  and $FC        ; offsets 0..3
  or h
%ENDIF
  jr nz,.fresh
%IF Tbug
  ld a,(VdRows)
  cp l
  jr c,.fresh
  jr z,.fresh
%ENDIF
  ld hl,VwSaved
  ld de,VwTop
  ld bc,4
  ldir
  ret

.fresh:
  ld hl,VwSource    ; Keep the view Code
  res 7,(hl)     ; chose.
  ret
