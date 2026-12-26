; TAS encode routines from encode.

; encode emits the form at HL, with the
; operand codes in K1 and K2. It places
; those codes in the opcode, then writes
; any prefix, the opcode and the fields
; in Z80 order, and ends the statement.
; It loads the class bytes into B and C.

encode:
  pop bc         ; Drop the form count:
                 ; this form is taken.
  ld b,(hl)      ; B is the first class
                 ; byte.
  inc hl
  ld c,(hl)      ; C is the second.
  inc hl
  ld a,(OPDL)    ; D is the opcode so
  add a,(hl)     ; far, with what a
  ld d,a         ; shared list adds.
  ld a,b         ; The field routines
                 ; read the classes
                 ; later.
  ld (FORM1),a
  ld a,c
  ld (FORM2),a
  ld a,(K1)      ; The first operand's
                 ; code.
  ld e,b         ; E's bits 5-6 say
                 ; where it goes.
  call place     ; A is the code,
                 ; shifted to its place.
  or d           ; Merged into the
                 ; opcode.
  ld d,a
  ld a,(K2)      ; The second operand's
                 ; code.
  ld e,c         ; Its place comes from
                 ; the second class
                 ; byte.
  call place     ; A is that code in its
                 ; place.
  or d           ; Merged in too.
  ld d,a         ; D is the whole
                 ; opcode.
  ld hl,(PTR)    ; Emission starts at
                 ; the cursor.
  ld a,(IXP)     ; Any index prefix
                 ; comes first of all.
  or a
  jr z,.nopfx    ; A plain instruction
                 ; has no prefix.
  ld (hl),a      ; The DDh or FDh.
  inc hl

.nopfx:
  bit 7,b        ; Bit 7 of the first
                 ; class byte means CB.
  jr z,.notcb    ; Not the CB group.
  ld (hl),$CB
  inc hl
  ld (PTR),hl    ; The cursor passes the
                 ; prefix and CB.
  push de        ; D keeps the opcode
                 ; over disp.
  call disp      ; In the CB group the
                 ; displacement comes
                 ; first.
  pop de         ; D is the opcode
                 ; again.
  ld hl,(PTR)    ; The opcode goes after
                 ; the displacement.
  ld (hl),d
  inc hl
  ld (PTR),hl    ; The cursor passes the
                 ; opcode.
  jr .imm

.notcb:
  bit 7,c        ; Bit 7 of the second
                 ; class byte means ED.
  jr z,.plain    ; Not the ED group
                 ; either.
  ld (hl),$ED
  inc hl

.plain:
  ld (hl),d      ; The opcode.
  inc hl
  ld (PTR),hl    ; The cursor passes the
                 ; bytes so far.
  call disp      ; Any displacement
                 ; follows the opcode.

.imm:
  ld ix,OP1      ; Immediate fields
                 ; follow in operand
                 ; order.
  ld a,(FORM1)
  call immed     ; The first operand's
                 ; field, if it has one.
  ld ix,OP2      ; The second operand.
  ld a,(FORM2)
  call immed     ; Its field, if it has
                 ; one.
  ld hl,(SRCP)   ; Restore the source
                 ; pointer from SRCP.
  jp stmtEnd     ; The statement ends
                 ; here.

; place shifts a code to its place in
; the opcode. Takes A the code and E a
; form byte, whose bits 5-6 say 0 none,
; 1 bits 0-2, 2 bits 3-5, 3 bits 4-5.
; Returns A. A place of 0 goes with a
; code of 0. Changes H.

place:
  ld h,a         ; H keeps the code.
  ld a,e
  rlca           ; Three rotates bring
                 ; bits 5-6 down to 0-1.
  rlca
  rlca
  and 3          ; A is the place.
  cp 2           ; Places 0 and 1 need
                 ; no shift.
  ld a,h         ; The code again; LD
                 ; keeps the carry.
  ret c          ; Carry: the code goes
                 ; in unshifted.
  add a,a        ; Three doublings put
                 ; it at bits 3-5.
  add a,a
  add a,a
  bit 5,e        ; Bit 5 of the form
                 ; byte is set for place
                 ; 3.
  ret z          ; Place 2 stops at bits
                 ; 3-5.
  add a,a        ; One more doubling:
                 ; bits 4-5 for place 3.
  ret

; Load the operand word and test for
; an unresolved symbol. NZ if pending.

opVal:
  ld l,(ix+OVAL)
  ld h,(ix+OVAL+1)
  bit 7,(ix+OVK)
  ret

; disp emits the displacement of an
; indexed operand at the cursor, known
; or pending. JP (IX) and instructions
; on IX itself have none. Advances
; the cursor.

disp:
  ld a,(IXP)     ; The instruction's
                 ; index prefix.
  or a
  ret z          ; No index register: no
                 ; displacement.
  ld ix,OP1      ; Try the first
                 ; operand.
  ld a,(FORM1)
  and $1F        ; Its class.
  cp C_MHLX      ; JP (IX) is indexed
                 ; with no displacement.
  ret z          ; So it has no byte
                 ; here.
  call isIdx     ; NZ: the first operand
                 ; is the indexed one.
  jr nz,.got
  ld ix,OP2      ; Otherwise try the
                 ; second.
  call isIdx
  ret z          ; INC IX and the like:
                 ; a pair, no
                 ; displacement.

.got:
  ld a,4         ; Its field's text.
  call tsIns
  ld de,(PTR)    ; DE is where the
                 ; displacement byte
                 ; lands.
  ld c,FK_DISP
  call opVal
  jr nz,fwd1
  ld a,l
  rlca           ; Bit 7 of the low byte
                 ; goes to carry.
  sbc a,a        ; A is that bit
                 ; repeated.
  cp h           ; A signed byte's high
                 ; byte is just that.
  jp nz,erRng
  ld a,l
  jr emit1

; isIdx gives NZ when operand IX is the
; indexed one: a byte operand with a
; prefix.

isIdx:
  ld a,(ix+OKND)
  cp K_R8
  jr z,.r8
  xor a          ; Z: not indexed.
  ret

.r8:
  ld a,(ix+OIXP)
  or a           ; NZ if indexed.
  ret

; immed emits operand IX's value field,
; if its class has one. Takes A a form
; byte. Classes C_N to C_E are
; contiguous and are the only ones with
; a field.

immed:
  and $1F        ; The class.
  sub C_N        ; Value classes count
                 ; from zero.
  ret c          ; Below C_N: no field.
  cp C_E-C_N+1   ; Classes past C_E have
                 ; no field here.
  ret nc
  ld de,(PTR)    ; DE at the field.
  call tsImm     ; Its text.
  cp C_E-C_N     ; C_E is a relative
                 ; target.
  jr z,relFld
  dec a          ; Class 1 is C_NN.
  jr z,.word     ; A word field.
  dec a          ; Class 2 is C_MNN.
  jr z,.word     ; A word field too.

; C_N and C_PN are left: byte fields.
; fits has checked a known one's range.

  ld c,FK_BYTE
  call opVal
  ld a,l
  jr z,emit1
  xor a          ; A zero waits in the
                 ; field.
  jr emit1

.word:
  call opVal
  jr z,.val
  ld hl,0        ; Zeros wait in a
                 ; forward field.

.val:
  ld a,l
  ld (de),a
  inc de
  ld a,h
  ld (de),a
  dec de         ; DE back at the field.
  ld c,FK_WORD
  call opRef
  call adv1
  jr adv1

; fwd1 emits a forward byte field of
; kind C that forbids LOW or HIGH.

fwd1:
  ld a,(ix+OVK)
  and VK_LOW+VK_HI
  jp nz,erKnow   ; It cannot wait here.

; A is 0, which waits in the field.
; emit1 stores A at DE for operand IX,
; settles field kind C and advances.

emit1:
  ld (de),a
  call opRef

; adv1 moves the cursor past a
; one-byte field.

adv1:
  ld hl,(PTR)    ; The cursor is read
                 ; afresh: a slide moves
                 ; it.
  inc hl
  ld (PTR),hl
  ret

; relFld emits a relative field at DE
; for operand IX. A known target becomes
; a distance from the address after the
; field; a forward one waits, and cannot
; be LOW or HIGH. Advances the cursor.

relFld:
  ld c,FK_REL
  call opVal
  jr nz,fwd1
  push de        ; The field waits.
  push hl        ; The target waits.
  call here      ; DE is the field's own
                 ; address.
  pop hl
  inc de         ; A jump counts from
                 ; the byte after it.
  or a
  sbc hl,de      ; HL is the distance.
  pop de         ; DE is the field
                 ; again.
  ld a,l
  rlca           ; Bit 7 of the low byte
                 ; goes to carry.
  sbc a,a        ; A is that bit
                 ; repeated: 00h or FFh.
  cp h           ; A signed byte's high
                 ; byte is just that.
  jp nz,erFar    ; The target is out of
                 ; range.
  ld a,l
  jr emit1

; opRef marks the field at DE for a
; driver, or queues operand IX's
; reference. Takes C the field's kind;
; LOW(F) or HIGH(F) replaces it.

opRef:
  ld b,(ix+OVK)
  bit 7,b
  jp z,markF
  call pendK
  ld l,(ix+OSYM)

; HL is the symbol the field waits on.

  ld h,(ix+OSYM+1)
  ld c,(ix+OVAL)    ; The addend.
  ld b,(ix+OCOL)    ; The column.
  jp pendH

; pendK checks B's addend kind for a
; driver and maps LOW or HIGH into the
; field kind A, from plain kind C.
; Keeps DE, HL and IX.

pendK:
  ld a,b
  and 3          ; The addend's kind, in
                 ; the low two bits.
  push bc
  call absQ      ; Refused in a driver
                 ; unless absolute.
  pop bc
  ld a,b
  and VK_LOW+VK_HI
  jr z,.plain
  ld c,FK_LOW
  and VK_LOW
  jr nz,.plain
  ld c,FK_HIGH

.plain:
  ld a,c
  ret
