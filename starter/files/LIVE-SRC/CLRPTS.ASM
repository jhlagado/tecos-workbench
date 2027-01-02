; A changed layout invalidates
; address breakpoints.

clearPts:
  ld hl,BpTab
  ld b,16

.scan:
  ld (hl),0
  inc hl
  djnz .scan
  or h           ; NZ, NC
  ld (BpFlag),a
  ret
