; CP/M disk parameter blocks, one for
; each size of volume. DSM is the last
; block and DRM the last directory
; entry, both from 0. AL0 and AL1 keep the
; directory's blocks. CKS is 0, so the
; BDOS does not look for a changed card.
; OFF is 0: no system tracks.

; G8M: 8 MiB, 4 KiB blocks

DPB8M:
  DW 64            ; records a track
  DB 5,31,1        ; BSH, BLM, EXM
  DW 2047,511      ; DSM, DRM
  DB 240,0         ; AL0, AL1
  DW 0,0           ; CKS, OFF

; The card header starts with this.

FMTMAG:
  DB "TECOSVOL"

; G2M: 2 MiB, 4 KiB blocks

DPB:
  DW 64            ; records a track
  DB 5,31,1        ; BSH, BLM, EXM
  DW 511,511       ; DSM, DRM
  DB 240,0         ; AL0, AL1
  DW 0,0           ; CKS, OFF
