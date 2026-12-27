name:
  bit 4,b        ; QUIET?
  ret nz         ; Yes.
  push hl        ; Keep the bytes
  push bc        ; and the flags.
  ex de,hl       ; The names.
  call tabStr    ; Printed.
  pop bc         ; The flags.
  pop hl         ; The bytes.
  ret            ; Return.

; (HL) to (IX+d) or (IY+d): substituted,
; and no H, L or HL after it.

disp:
  ld a,b         ; The flags,
  or $C0         ; both set.
  ld b,a         ; Kept.

; JP (IX) and JP (IY) have no
; displacement.

  ld a,(DecFlow)
  cp 12          ; JP (rr)?
  jr nz,.d       ; No.
  ld a,d         ; Its register:
  ld (DecCond),a    ; 1 IX, 2 IY.
  add a,O_IHL    ; (IX) or (IY).
  jr fixN        ; Printed.

; (IX+d) or (IY-d).

.d:
  call sep       ; Space or comma.
  ld a,'('       ; Opened.
  call ech       ; Printed.
  ld a,d         ; IX or IY,
  add a,O_HL     ; from HL,
  call fixA      ; printed.
  ld a,(hl)      ; The displacement.
  call dispName

; Print a closing parenthesis, unless
; QUIET.
; In B. Keeps BC, DE, HL.

close:
  ld a,')'       ; Closed.

; Print the character in A, unless
; QUIET.
; In A, B. Keeps BC, DE, HL.

ech:
  bit 4,b        ; QUIET?
  ret nz         ; Yes.
  jp putc        ; Printed.

; Print what separates an operand from
; the text before it: a space after the
; mnemonic, a comma after an operand.
; In B. Out B. Keeps AF, C, DE, HL.

sep:
  push af        ; Keep A.
  bit 3,b        ; An operand before?
  set 3,b        ; One now.
  ld a,' '       ; A space,
  jr z,.out      ; the first.
  ld a,','       ; A comma.

.out:
  call ech       ; Printed.
  pop af         ; A.
  ret            ; Return.

; A = list code: A = Area[code - YBASE +
; y], which is LCc[code - YBASE
; - 4 + y]; an index into LCc itself is
; the condition

yLook:
  sub YBASE+4    ; Index within LCc,
                 ; before y.
  ld e,a         ; Kept.
  call yOf       ; y.
  add a,e        ; The index.
  cp 8           ; In LCc?
  jr nc,look     ; No.
  ld (DecCond),a    ; The condition.

look:
  ld de,LCc      ; A = LCc[A].
  add a,e        ; DE = LCc+A.
  ld e,a         ; Low.

; Carry advances the lookup page.

  jr nc,.nc      ; None.
  inc d          ; Carry.

.nc:
  ld a,(de)      ; The value.
  ret            ; Return.

; The opcode's y field, bits 3 to 5.
; In C. Out A. Keeps BC, DE, HL.

yOf:
  ld a,c         ; The opcode's
  rrca           ; bits 3-5,
  rrca           ; moved
  rrca           ; down:
  and 7          ; y.
  ret            ; Return.
