; SHELL.COM's command table search.
; Included by shell.asm.

; Enter the handler of PIECE's word, in
; upper case, from the table at DE, with
; HL after the word. Return if it has
; none.

lookUp:
  ld hl,(PIECE)

.byte:
  ld a,(de)
  and $7F        ; without its end mark
  cp (hl)
  jr nz,.skip    ; another word
  inc hl
  ld a,(de)
  inc de
  rla            ; carry: its last byte
  jr nc,.byte
  ld a,(hl)
  or a
  jr z,.found
  cp SPACE
  jr nz,.next    ; a longer word

.found:
  ex de,hl
  ld c,(hl)      ; the handler
  inc hl
  ld h,(hl)
  ld l,c
  push hl        ; run by the RET
  ex de,hl
  ret

.skip:
  ld a,(de)      ; past the keyword
  inc de
  rla
  jr nc,.skip

.next:
  inc de         ; past its handler
  inc de
  ld a,(de)
  or a
  jr nz,lookUp
  ret
