; Instruction assembly parses the
; operands into two records. It emits
; the first matching form from the
; mnemonic's table entry.

; A count points to inline forms.
; One shared descriptor supplies both
; a list and its opcode contribution.

doIns:
  ld a,(de)
  ld b,0
  cp $13
  jr c,.own
  sub $40
  cp 20
  jr nc,.fixed
  ld b,a
  and 7
  rlca
  rlca
  rlca
  ld de,ShAlu
  bit 4,b
  jr nz,.bit
  bit 3,b
  jr z,.delta
  ld de,ShShift
  jr .delta

.bit:
  ld de,ShBit
  rlca
  rlca
  rlca

.delta:
  ld b,a
  jr .own

.fixed:
  ld a,(de)
  xor $80        ; ED opcodes lie in
  ld b,a         ; $40..$BF. HALT is
  ld de,ShPlain  ; the exception.
  cp $76
  jr z,.own
  sub $40
  jp m,.own
  ld de,ShEd

.own:
  ld a,b
  ld (OPDL),a
  ld (FORMP),de  ; The entry waits while
                 ; the operands are
                 ; parsed.
  xor a          ; Kind 0 is the one an
                 ; absent operand fits.

  ld (WAITC),a   ; An instruction leaves
                 ; waiting labels code.

; Clear kind, code, prefix and bare
; flag in pairs before either operand.

  push hl
  ld hl,0
  ld (OP1+OKND),hl
  ld (OP2+OKND),hl
  ld (OP1+OIXP),hl
  ld (OP2+OIXP),hl
  pop hl
  call eolSk     ; An instruction may
                 ; have no operands.
  jr z,.match    ; None: go straight to
                 ; the forms.
  cp '\\'        ; Nor before a
                 ; backslash.
  jr z,.match
  ld ix,OP1      ; oper fills the record
                 ; at IX.
  call oper
  call skipB
  cp ','         ; A comma means a
                 ; second operand.
  jr nz,.match   ; One operand; a third
                 ; fails at stmtEnd.
  inc hl         ; Past the comma.
  ld ix,OP2      ; The second operand's
                 ; record.
  call oper

.match:
  ld (SRCP),hl   ; The source waits: HL
                 ; walks the forms now.

; B takes the first operand's prefix.

  ld a,(OP1+OIXP)
  ld b,a

; C takes the second's.

  ld a,(OP2+OIXP)
  ld c,a
  or b           ; A is non-zero if
                 ; either has a prefix.
  ld (IXP),a     ; The prefix the
                 ; emitted bytes will
                 ; use.

; IX beside IY or plain HL is
; refused now.

  call nz,ixPair
  ld hl,(FORMP)  ; The mnemonic's table
                 ; entry.
  ld b,(hl)      ; B counts its forms.
  inc hl         ; HL at the first
                 ; form's class byte.

.form:
  push bc        ; The count waits while
                 ; this form is tried.
  ld a,(hl)      ; The first class byte.
  and $1F        ; Its low five bits are
                 ; the class.
  ld ix,OP1      ; The first operand
                 ; against that class.
  call fits      ; Carry: this operand
                 ; does not fit.
  jr c,.nofit    ; Try the next form.
  ld (K1),a      ; The code fits
                 ; returned, for the
                 ; opcode.
  inc hl         ; Look at the second
                 ; class byte.
  ld a,(hl)
  dec hl         ; HL stays at the
                 ; form's start.
  and $1F        ; The second operand's
                 ; class.
  ld ix,OP2      ; An absent operand
                 ; fits the class for
                 ; none.
  call fits      ; Carry: this operand
                 ; does not fit.
  jr c,.nofit    ; Try the next form.
  ld (K2),a      ; The second code, for
                 ; the opcode.
  cp 6           ; Code 6 is (HL).
  jr nz,.cand    ; Any other second code
                 ; cannot be (HL).
  call haltQ     ; Carry: both operands
                 ; are (HL).
  jr c,.nofit    ; LD (HL),(HL) would be
                 ; HALT's opcode.

.cand:
  ld a,(IXP)     ; The usual case has no
                 ; index register.
  or a
  jr z,encode    ; No prefix: this form
                 ; is taken.
  call ixForm    ; Some forms have no
                 ; indexed version.
  jr nc,encode   ; No carry: this form
                 ; is taken.

.nofit:
  inc hl         ; Step over the form's
                 ; three bytes.
  inc hl
  inc hl
  pop bc         ; The form count again.
  djnz .form     ; Each form in turn.

badForm:
  jp erForm      ; No form fits: the
                 ; operands are invalid.

; ixPair checks an instruction with an
; index register. Takes B and C the two
; operands' prefixes, at least one not
; zero. IX with IY, or an index register
; beside plain HL or (HL), is an error.
; Changes A, C and HL.

ixPair:
  ld hl,OP1
  ld a,b
  or a
  jr z,.plain    ; The first has no
                 ; prefix.
  ld hl,OP2
  ld a,c
  or a
  jr z,.plain    ; The second has none.
  cp b           ; Two must be the same.
  ret z
  jr badForm

.plain:
  ld a,(hl)      ; The plain operand's
                 ; kind.
  inc hl         ; HL at its code.
  ld c,6         ; As a byte, (HL) is 6.
  dec a          ; K_R8 is 1.
  jr z,.code
  dec a          ; K_RR is 2.
  ret nz         ; Other kinds are
                 ; allowed.
  ld c,2         ; As a pair, HL is 2.

.code:
  ld a,(hl)
  cp c
  ret nz
  jr badForm

; haltQ returns carry if both operands
; are (HL) or the indexed form of it,
; the one LD pair that has no
; instruction. K2 is known to be 6.
; Keeps HL.

haltQ:
  ld a,(K1)      ; The first operand's
                 ; code.
  cp 6           ; Again 6 is (HL).
  jr nz,.no      ; The first operand is
                 ; not (HL).

; Code 6 means (HL) only for a
; byte operand.

  ld a,(OP1+OKND)
  cp K_R8
  jr nz,.no      ; The first is some
                 ; other kind.

; The same for the second operand.

  ld a,(OP2+OKND)
  cp K_R8
  jr nz,.no      ; The second is some
                 ; other kind.
  scf            ; Carry: this form is
                 ; refused.
  ret

.no:
  or a           ; No carry: this form
                 ; may stand.
  ret

; ixForm returns carry if the form at HL
; cannot take an index register: any
; with (C), and any with an ED prefix.
; Keeps HL.

ixForm:
  ld a,(hl)      ; The first class byte.
  and $1F        ; The first operand's
                 ; class.
  cp C_MC        ; (C) has no indexed
                 ; form.
  jr z,.no
  inc hl         ; Look at the second
                 ; class byte.
  ld a,(hl)
  dec hl         ; HL stays at the
                 ; form's start.
  rlca           ; Bit 7 of this byte
                 ; means ED: it goes to
                 ; carry.
  jr c,.no       ; ED forms have no
                 ; indexed version.
  rrca           ; The byte comes back,
                 ; for its class.
  and $1F        ; The second operand's
                 ; class.
  cp C_MC        ; (C) has no indexed
                 ; form here either.
  jr z,.no
  or a           ; No carry: the form
                 ; can be indexed.
  ret

.no:
  scf            ; Carry: the form is
                 ; skipped.
  ret
