; GOTO, GO TO, GOSUB and RETURN. Each
; target line's address comes from the
; line table, or a label's from its row
; in the symbols: pass 1 leaves one not
; yet read as zero, and in pass 2 a
; missing one is UNDEF'D STATEMENT at
; compile time. A GOTO emits a JP to
; the target, three bytes. A GOSUB
; first emits a CALL to the control
; module's push of a seven-byte frame,
; three more, which takes the line from
; the context and the continuation, the
; code after the JP, from its return.
; RETURN calls the control module's
; RETURN, which gives that address in
; HL, and jumps to it.

; Compile GOTO, with HL after its token,
; or at a line number or label that
; stands for one, as after THEN. The
; rest of the line is not reached, so
; compiling resumes at the ELSE of an IF
; still open, or at the next line. Main
; registers change.

tryGoto:
  xor a          ; no frame
  ld (GSFLAG),a  ; 0 GOTO, 1 GOSUB
  jr xfer

; Compile GOSUB, with HL after its
; token. The frame is pushed before the
; jump, so a full control stack is
; OUT OF MEMORY first, as in the
; reference. RETURN resumes after the
; statement, at its first colon outside
; quotes. Main registers change.

tryGsub:
  ld a,1         ; push a frame
  ld (GSFLAG),a  ; 0 GOTO, 1 GOSUB

; The control module holds the push.

  ld (MODCTRL),a

; Shared by both: the source cursor
; after the keyword stays on the stack.

; GOSUB's frame push is in the control
; module, which needs the transfer
; module. A GOTO is a plain JP and
; needs neither.

xfer:
  ld a,(GSFLAG)
  or a           ; GOSUB?
  call nz,setGo  ; the transfer module
  push hl        ; the source cursor
  call onDest    ; DE = the target
  jr genxfer

; Compile GO, with HL after its token:
; only GO TO is taken, as GOTO, and GO
; followed by anything else is SYNTAX.
; Main registers change.

tryGo:
  rst $20
  cp $A4         ; the TO token
  jp nz,synErr   ; GO without TO
  inc hl         ; past TO
  jr tryGoto

; Emit the transfer, a JP straight to
; the target line's code. Pass 2 has
; every line's address, and a missing
; one is UNDEF'D STATEMENT here, so the
; jump needs no run-time check. GOSUB
; first pushes its frame. The stack
; holds the source cursor after the
; keyword.

genxfer:
  ld (GODEST),de
  ld a,(GSFLAG)
  or a           ; GOTO: no frame
  jr z,xferJump
  ld a,$CD       ; CALL the frame push
  ld de,CT_PUSH
  call emitCt

xferJump:
  ld a,$C3       ; JP the target
  rst $08
  ld de,(GODEST)
  call wordOut        ; its address
  pop hl         ; the source cursor
  ld a,(GSFLAG)
  or a           ; GOTO: the rest is
  jr z,goSkip    ; not reached
  call onDest    ; past the line again
  call spendSt   ; RETURN resumes here
  jp nz,synErr
  jp nextStmt

; A GOTO ends its branch. Compiling
; resumes at the ELSE of an IF still
; open, or at the next line. Text after
; a line number is ignored, but only the
; statement's end or a REM may follow a
; label.

goSkip:
  rst $20
  call nmNotDig  ; a label?
  jr nc,goElse
  call onDest    ; past it again
  call spendSt   ; statement end?
  jr z,goElse
  cp $8F         ; or REM, as in BASIC
  jp nz,synErr

goElse:
  ld a,(ELSDEP)
  or a           ; an IF awaits ELSE?
  jp z,scan
  call elMatch   ; HL at its ELSE
  jp z,statemen
  jp scan        ; none on this line

; Compile RETURN, with HL after its
; token. Text after it in the statement
; is SYNTAX. Emit CALL to the control
; module's RETURN, which takes the
; frame, a RETURN WITHOUT GOSUB raised
; through the transfer module, then
; JP (HL) to the continuation. Any
; statements after it are compiled as
; usual although nothing reaches them.
; Main registers change.

tryRet:
  ld a,1         ; the control module

; And the transfer module for its error.

  ld (MODCTRL),a
  ld (MODGO),a
  call spendSt   ; the statement's end?
  jp nz,synErr   ; text after RETURN
  ld a,$CD       ; CALL its RETURN
  ld de,CT_RET
  call emitCt
  ld a,$E9       ; JP (HL)
  rst $08
  jp nextStmt
