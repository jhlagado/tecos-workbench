; With labels, a label at LsAt gets a
; row of its own, NAME:, above its
; instruction, but never the last row.
; sName finds none without labels.

cdLabel:
  ld a,(CdLine)
  cp 3
  ret nc
  call lcdRow
  ld hl,(LsAt)
  call sName
  jr c,.none
  ld a,':'
  call putc
  ld hl,CdLine
  inc (hl)

.none:
