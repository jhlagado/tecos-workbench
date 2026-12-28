; The statement loop: each source line
; becomes a label, an equate, a
; directive or an instruction. The
; source pointer stays in HL throughout
; the parser.

; newLine starts a line with HL at its
; first byte and checks the room.

newLine:
  call lineIn
  call roomQ     ; Room for the line's
                 ; bytes, before it is
                 ; read.

; This reads the statement on this line.
; It reads the first name and checks
; whether it is a label, an instruction,
; a directive or the name of an equate,
; and leaves for the routine that
; handles that. A blank line goes
; straight on.

  call skipB
  call tsLine0   ; A line for the TBG.
  ld (ERRP),hl   ; Errors in this
                 ; statement point here.
  ld (MNPOS),hl  ; Form errors will name
                 ; the operation.
  cp '%'         ; % at a line's start
                 ; is a directive.
  jp z,percent
  call eolQ      ; A comment, or
                 ; nothing, on the line.
  jp z,lineEnd   ; On to the next line.
  cp '.'         ; A period starts a
                 ; private name.
  jr z,.priv

; Fold the byte through the class table.

  ld d,HIGH(CLS)
  ld e,a
  ld a,(de)      ; The byte's class.
  cp 'A'         ; A class of 'A' or
                 ; above is a letter or
                 ; _.
  jp c,erBeg     ; Nothing else starts a
                 ; statement.
  xor a          ; A global name.
  call getNmA
  jr .name

.priv:
  call getPriv

.name:
  call tsName    ; The name, folded,
                 ; into NAMBUF.
  call skipB     ; What follows the
                 ; name?
  cp ':'         ; A colon makes it a
                 ; label, whatever it
                 ; spells.
  jr z,doLabel   ; So LD: is a legal
                 ; label.
  ld a,(PRIVF)   ; A private name cannot
                 ; be an operation.
  or a
  jr nz,.equ
  call mnLook    ; Z and DE at the entry
                 ; if it is an
                 ; operation.
  jr z,operate

.equ:
  call isEqu     ; Otherwise only NAME
                 ; EQU value is left.
  jp nz,erUnk    ; Nothing it could be.

; doEqu finishes NAME EQU value with HL
; at the value. The symbol record comes
; first since evaluating the value
; reuses NAMBUF. The value must be known
; now; an equate leaves the private
; scope open.

doEqu:
  call tsEqu     ; An equate's record.
  push hl        ; The source waits
                 ; while the record is
                 ; found.
  call lookup
  call tsDef     ; HL is the name's
                 ; record.
  ex (sp),hl     ; The record waits; HL
                 ; is the source again.
  call expr
  call tsD0      ; C:DE and B are the
                 ; value.
  bit 7,b        ; Bit 7 of the kind:
                 ; not known yet.
  jp nz,erKnow   ; An equate's value
                 ; must be known now.
  ex (sp),hl     ; HL is the record, the
                 ; source on the stack.
  call define    ; This also patches
                 ; what waits on the
                 ; name.
  pop hl         ; The source again.
  jr stmtEnd     ; The statement ends
                 ; here.

; doLabel defines the name in NAMBUF as
; a label, HL at its colon. LABEL: EQU
; value is an equate after all. A global
; label closes the private scope first.
; If an operation follows the label on
; the line it is run from here.

doLabel:
  inc hl         ; Past the colon.
  call skipB     ; What follows the
                 ; colon?
  call isEqu     ; LABEL: EQU value is
                 ; an equate after all.
  jr z,doEqu
  push hl        ; The source waits over
                 ; the definition.
  ld a,(PRIVF)
  or a           ; Non-zero: a private
                 ; label.

; A private label stays in its scope.

  jr nz,.private
  call closeSc   ; A global label ends
                 ; the last scope.
  ld a,1         ; Private labels are
                 ; legal from now on.
  ld (SCOPE),a   ; SCOPE marks the start
                 ; of a global label's
                 ; private scope.

.private:
  call lookup
  call tsDef     ; HL is the label's
                 ; record.
  push hl
  call here      ; DE is the cursor's
                 ; address: the value.
  pop hl         ; HL is the record.
  call waitAdd   ; A global label waits
                 ; for its class.
  ld c,0         ; A label's value is
                 ; never negative.

; Relocatable, and bit 7 marks a label.

  ld b,VK_REL+$80
  call define    ; This also patches
                 ; what waits on the
                 ; name.
  pop hl         ; The source again.
  call eolSk     ; Anything after the
                 ; label?
  jr nz,piece    ; A label alone on its
                 ; line:
  call tsLabel   ; its record.
  jr lineEnd

; piece reads an operation after a label
; or a backslash, HL at its name. Only
; an operation can be here, so a label,
; an equate, a % word or nothing is an
; error.

piece:
  ld (ERRP),hl   ; Errors now point at
                 ; the operation.
  ld (MNPOS),hl
  call nameQ     ; Only an operation
                 ; can be here.
  call getName   ; The operation's name,
                 ; into NAMBUF.
  call skipB     ; HL at the operands.
  call mnLook    ; Z and DE at the entry
                 ; if it is an
                 ; operation.
  jp nz,erUnk    ; A label or an equate
                 ; cannot be here.

; Only $13 to $1E select a directive.
; tsOp preserves the index and carry.

operate:
  ld a,(BSSON)
  or a
  call nz,bssOp
  ld a,(de)
  sub $13
  cp 12
  call tsOp
  jp nc,doIns
  ld de,DIRTAB

; swJp jumps to word A of the table at
; DE. Keeps HL.

swJp:
  push hl        ; The source waits.
  call tabW
  pop hl         ; The source again.
  push de        ; Returning goes to the
  ret            ; handler.

; Entry A at HL is a byte offset
; from DE. Return the address in HL.

tabB:
  push de
  ld e,a
  ld d,0
  add hl,de
  ld l,(hl)
  ld h,d
  pop de
  add hl,de
  ret

; tabW reads word A of the table at DE
; into DE. Changes HL.

tabW:
  add a,a        ; A word for each.
  ld l,a
  ld h,0         ; HL is the offset.
  add hl,de      ; HL at the handler's
                 ; word.
  ld e,(hl)
  inc hl
  ld d,(hl)      ; DE is the word.
  ret

; stmtEnd is where every statement
; finishes, with HL after its operands.
; A backslash starts the next statement
; on the line. Otherwise only a comment
; or the line's end may follow.

stmtEnd:
  call tsEnd     ; Its record.
  call skipB
  cp '\\'        ; Another statement
                 ; follows on the line.
  jr nz,oneEnd
  inc hl         ; Past the backslash.
  call roomQ     ; Room for its bytes,
                 ; as for a new line.
  call skipB
  call tsNext
  jr piece

; oneEnd ends a line that takes no
; backslash: a % line, and the last
; statement of any line.

oneEnd:
  call endQ      ; Only a comment or the
                 ; line's end may
                 ; follow.

; lineEnd takes HL at a line's end:
; its comment, or its last byte. A
; line's code, with the blanks before
; its comment, has at most 128
; characters, so that no line depends
; on where it falls in the window. EOFCH
; means this file is finished; anything
; else moves on to the next line.

lineEnd:
  call tsLineE   ; Its comment.
  ld de,(LINEP)
  push hl
  or a
  sbc hl,de      ; HL is the code's
                 ; length.
  ld bc,-129
  add hl,bc      ; Carry: 129 or more.
  pop hl
  jr c,long
  ld a,(hl)      ; The byte the line
                 ; stopped at.
  cp EOFCH       ; Statements stop
                 ; there; comments pass.
  jp z,eofHook   ; This file is
                 ; finished.
  call eolNext   ; Past the line ending.
  jp newLine     ; The next line.

; long refuses a line whose code is too
; long, at its 129th character.

long:
  ld hl,128
  add hl,de      ; DE is still LINEP.
  ld (ERRP),hl
  jp erLine

; lineIn takes HL at a line's first
; byte. It slides the source window if
; the line starts too near its end,
; keeps the line's start for error
; columns and counts the line. Changes
; A, BC and DE.

lineIn:
  ld a,h
  cp WNLIMH      ; Does this line start
                 ; on the last page?
  call nc,refill
  ld (LINEP),hl  ; Columns are measured
                 ; from here.
  ld (ERRP),hl   ; An error points here.
  ld de,(LINENO)
  inc de
  ld (LINENO),de
  ret
