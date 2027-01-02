; The compact LCD rows. Without the VDP,
; four rows of Hex or Text have a gutter
; before each byte. The VDP's grid comes
; later, from vDump.

lcdBytes:
  call memTop    ; HL the top, B a row
                 ; and C the page.
  call vWidth
  jp z,lcdShow
  ld de,LcdMem

.row:
  push bc
  call isText
  jr z,.addr
  inc de

.addr:
  call lcdW

; The low byte finds the selection.

.byte:
  ld a,(MmCur)
  cp l
  jr nz,.gap
  ld a,(MmEdit)
  or a
  ld a,'>'
  jr z,.mark
  ld a,'*'

.mark:
  ld (de),a
  ld a,(MmPend)
  or a
  jr z,.gap
  inc de
  call lcdDigit
  ld a,'_'
  ld (de),a
  inc de
  inc hl
  jr .next

.gap:
  inc de
  call isText
  ld a,(hl)
  inc hl
  call memCell

.next:
  djnz .byte
  pop bc
  call isText
  jr z,.left     ; A Text row fills the
                 ; line.
  inc de
  inc de
  inc de

.left:
  ld a,c
  sub b
  ld c,a
  jr nz,.row
  call isText
  jp z,lcdShow
  jp lcdFlags
