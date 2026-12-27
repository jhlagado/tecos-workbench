; The drives' labels, kept in RLBL, and
; the prompt's d:NAME.

; HL = drive A's 11 bytes in RLBL.
; Changes AF and BC.

RLBLADR:
  ld hl,RLBL     ; drive A:'s
  ld bc,11
  inc a

RLA1:
  dec a
  ret z          ; at drive A's
  add hl,bc      ; the next drive
  jr RLA1

; Drive C's row of RLBL takes the label
; of descriptor IX, at a mount and at
; cold boot. Keeps BC, DE and IX;
; changes AF and HL.

lblSet:
  push bc
  push de
  ld a,c
  call RLBLADR   ; HL: the drive's row
  ex de,hl
  push ix
  pop hl
  ld bc,DLABEL   ; the label in IX's
  add hl,bc      ; descriptor
  ld bc,11
  ldir
  pop de
  pop bc
  ret

; Drive E as d:NAME, as the prompt
; shows it and service TN_PRMPT gives
; the shell, from RLBL: cold boot fills
; it, and each mount keeps its row, so
; no prompt reads the card. A drive past
; C: has no label, and a label's spaces
; are left out. Changes all.

drvVol:
  ld a,e
  push af        ; the drive
  add a,'A'
  ld e,a
  call PUTCHAR   ; the letter
  ld e,':'
  call PUTCHAR
  pop af
  cp MAXDRV
  ret nc         ; past C:
  call RLBLADR
  ld b,11

.byte:
  ld a,(hl)
  and $7F        ; ignore attribute bit
  cp SPACE
  jr z,.skip
  ld e,a
  call PUTCHAR   ; keeps BC/HL

.skip:
  inc hl
  djnz .byte
  ret
