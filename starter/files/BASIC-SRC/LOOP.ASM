%include "CLASSES.INC"
%include "CONSOLE.INC"
%include "CONTROL.INC"
%include "BINARY.INC"
%include "COMPARE.INC"
%include "INTEGER.INC"
Origin    EQU   CB_FOR+1*Shift
  ORG Origin
RT_PRINT  EQU   XPrint+2*Shift
RT_CTX    EQU   XRT_CTX+2*Shift
RT_BDS    EQU   XSafe+2*Shift
BCALL     EQU   XCall+2*Shift
BkKey     EQU   XKey+2*Shift
BkPoll    EQU   XPoll+2*Shift
BkCount   EQU   XCount+2*Shift
GORAIS    EQU   XGORAIS+3*Shift
CT_NEXT   EQU   XNext+4*Shift
F32BIN    EQU   XBin+5*Shift
F32CMP    EQU   XCmp+6*Shift
F32I16    EQU   CB_I16+I6_TOI+7*Shift
I16F32    EQU   CB_I16+I6_TOF+7*Shift

; FOR and NEXT. Each active loop has a
; frame in the control arena, on the
; same chain as the GOSUB frames, so
; NEXT finds its loop by variable when
; it runs, as in Microsoft BASIC. A
; frame is 28 bytes:
;
;   +0  tag 2 for an f32 variable, 3
;       for an integer one
;   +1  the frame below, or 0
;   +3  the variable's cell
;   +5  the loop body's address
;   +7  the FOR's BASIC line
;   +9  the limit
;   +13 the step
;   +17 1 when an f32 loop is counted
;       in 16 bits, else 0
;   +18 the count, limit and step as
;       signed words
;   +24 the f32 value NEXT last gave
;       the variable
;
; An f32 loop's limit and step are f32
; values. An integer loop's are signed
; words in the first two bytes of each
; field, so its NEXT is 16-bit work.
;
; An f32 loop whose start, limit and
; step are whole numbers within 32767
; is counted in 16 bits as well. NEXT
; adds and compares the count and
; stores it in the variable as an f32.
; If the program has changed the
; variable since, or the count would
; pass 32767, the loop goes back to f32
; arithmetic for good.
;
; The imports are the console context,
; the transfer module's error raise,
; the control module's CT_NEXT, with
; CTLIMIT the word before it, the f32
; add, F32CMP and F32I16.

CTLIMIT   EQU   CT_NEXT-2
CTHEAD    EQU   RT_CTX+6

; Keep the f32 limit at HL in FORLTMP,
; because the step's expression may
; reuse its slot before FORPUSH runs.
; BC, DE, HL and the flags change.

FORLIM:
  ld de,FORLTMP
  ld bc,4        ; one f32 value
  ldir
  ret

; A FOR whose integer variable has its
; start already, as BASEC's code makes
; it from integer values: the limit a
; word in DE, and BC the step's f32
; slot, or zero for STEP 1. HL is the
; variable's cell. As FORPUSHI, with no
; f32 limit to convert. Main registers
; change.

FORPUSHW:
  ld (FORLTMP),de   ; the limit
  ld a,b
  or c           ; STEP given?
  ld a,2         ; no: words both
  ld de,FORWONE  ; STEP 1, a word
  jr z,FPIW
  ld d,b
  ld e,c         ; the step's slot
  ld a,1         ; the limit a word
  jr FPIW

; A FOR whose integer variable runs
; from a constant to a constant limit,
; STEP 1. The CALL is followed by the
; variable's cell, its start as a word
; and the limit's four f32 bytes, then
; the body. Store the start, keep the
; limit and run on into FORPUSHI, as
; the long form does. Main registers
; change.

FORCONST:
  pop hl         ; the inline words
  ld e,(hl)
  inc hl
  ld d,(hl)      ; DE = the cell
  inc hl
  ld a,(hl)
  ld (de),a      ; the start's low byte
  inc hl
  inc de
  ld a,(hl)
  ld (de),a      ; and its high byte
  inc hl         ; HL = the limit
  dec de
  push de        ; the cell
  call FORLIM    ; HL = the body
  ex (sp),hl     ; HL = the cell
  ld de,0        ; STEP 1

; Push a FOR frame and run the body. HL
; is the variable's cell, DE the step's
; f32 slot, or zero for STEP 1, and the
; limit is in FORLTMP. The body is the
; code after the CALL, entered now for
; the first pass: the test is at NEXT.
; A frame for the same variable above
; the newest GOSUB is freed first, with
; every frame above it, as Microsoft
; BASIC does. No room is OUT OF MEMORY.
; Main registers change.

FORPUSHI:
  xor a          ; f32 limit and step

FPIW:
  ld (FORLW),a
  ld a,3         ; an integer variable
  jr FPTAG

; The same, for an f32 variable.

FORPUSH:
  ld a,2         ; an f32 variable

FPTAG:
  ld (FORTAG),a
  pop bc         ; the loop body
  ld (FORBODY),bc
  ld (FORVAR),hl
  ld a,d         ; the step's slot
  or e           ; STEP given?
  jr nz,FPSTEP
  ld de,FORONE   ; no: STEP 1

FPSTEP:
  ld (FORSTEP),de
  call FFIND     ; HL = its old frame
  jr c,FPROOM    ; none

; Free the old frame and all above it.

  ld (CT_NEXT),hl
  inc hl
  ld e,(hl)      ; the frame below
  inc hl
  ld d,(hl)      ; is the head now
  ld (CTHEAD),de

FPROOM:
  ld hl,(CT_NEXT)
  ld de,28       ; one FOR frame
  add hl,de
  jp c,FPFULL    ; past FFFFh
  ex de,hl       ; DE = its end
  ld hl,(CTLIMIT)
  or a           ; clear borrow
  sbc hl,de      ; inside the arena?
  jp c,FPFULL

; Fill the frame at CT_NEXT.

  ld hl,(CT_NEXT)
  ld a,(FORTAG)
  ld (hl),a      ; the tag
  inc hl
  ld bc,(CTHEAD)
  ld (hl),c      ; the frame below
  inc hl
  ld (hl),b
  inc hl
  ld bc,(FORVAR)
  ld (hl),c      ; the variable's cell
  inc hl
  ld (hl),b
  inc hl
  ld bc,(FORBODY)
  ld (hl),c      ; the body
  inc hl
  ld (hl),b
  inc hl
  ld bc,(RT_CTX)
  ld (hl),c      ; the FOR's line
  inc hl
  ld (hl),b
  inc hl
  ex de,hl       ; DE = limit field
  ld hl,FORLTMP
  ld bc,4        ; the limit
  ldir           ; into +9
  ld hl,(FORSTEP)
  ld bc,4        ; the step
  ldir           ; into +13
  xor a
  ld (de),a      ; +17: not counted

; An integer loop's limit and step
; become signed words, rounded down, as
; Level II's FOR converts them to the
; variable's type. An f32 loop is
; counted if it can be.

  ld a,(FORTAG)
  cp 3           ; an integer loop?
  jr nz,FPF32
  ld a,(FORLW)
  cp 2           ; words both?
  jr z,FPPUB
  ld hl,(CT_NEXT)
  ld de,9        ; the limit at +9
  add hl,de
  or a           ; the limit an f32?
  jr z,FPFLIM
  ld de,4        ; no: the step's
  add hl,de      ; field, +13
  jr FPFSTP

FPFLIM:
  call FPFLR     ; the limit

FPFSTP:
  call FPFLR     ; the step at +13
  jr FPPUB

FPF32:
  call FPCOUNT   ; counted if whole

; Publish the frame, then run the body.

FPPUB:
  ld hl,(CT_NEXT)
  ld (CTHEAD),hl
  ld de,28       ; one FOR frame
  add hl,de
  ld (CT_NEXT),hl
  ld hl,(FORBODY)
  jp (hl)        ; the first pass

; Round the f32 at HL down to a signed
; word, stored over its first two bytes,
; and step HL past the field. Out of
; range is F32I16's error. Main
; registers change.

FPFLR:
  push hl        ; the field
  ld d,h
  ld e,l         ; converted in place
  call F32I16    ; the floored word
  pop hl
  ld de,4        ; one field
  add hl,de
  ret

; Make the f32 frame at CT_NEXT a
; counted one when the variable, the
; limit and the step are all whole
; numbers within 32767. Main registers
; change.

FPCOUNT:
  ld hl,(FORVAR)
  call FPWHOLE   ; the start
  ret c
  ld (FORSH),de
  ld hl,(CT_NEXT)
  ld de,9        ; the limit at +9
  add hl,de
  call FPWHOLE
  ret c          ; not whole
  ld (FORIL),de
  ld hl,(CT_NEXT)
  ld de,13       ; the step at +13
  add hl,de
  call FPWHOLE
  ret c          ; not whole
  ld (FORIS),de
  ld hl,(CT_NEXT)
  ld de,17       ; the mark at +17
  add hl,de
  ld (hl),1      ; counted
  inc hl
  ex de,hl       ; DE = the words, +18
  ld hl,FORSH
  ld bc,6        ; count, limit, step
  ldir
  ld hl,(FORVAR)
  ld bc,4        ; the value it has
  ldir           ; into +24
  ret

; Return carry clear and DE the value
; when the f32 at HL is a whole number
; from -32767 to 32767, or carry set.
; An exponent of 142 or more, 32768 and
; up, is refused before F32I16 could
; raise an error. Main registers
; change.

FPWHOLE:
  push hl        ; the value
  inc hl
  inc hl
  ld a,(hl)
  rla            ; exponent bit 0
  inc hl
  ld a,(hl)
  adc a,a        ; A = the exponent
  pop hl
  cp 142         ; 32768 or more?
  ccf
  ret c
  push hl        ; the value again
  ld de,FORWRD
  call F32I16    ; rounded down
  ld hl,FORWRD
  ld de,FORCTMP
  call I16F32    ; and back to f32
  pop hl
  ld de,FORCTMP
  ld b,4         ; the same four bytes?

FPWSAME:
  ld a,(de)
  cp (hl)        ; whole if they match
  scf
  ret nz         ; carry: not whole
  inc hl
  inc de
  djnz FPWSAME   ; all four match
  ld de,(FORWRD)
  or a           ; carry clear
  ret

FPFULL:
  ld hl,(RT_CTX)
  ld de,FOROOM   ; OUT OF MEMORY
  ld b,FOROOMN
  jp GORAIS      ; never returns

%include "NEXT.ASM"

ModEnd:
Exports:
  DB "ZFR EQU ",0
  DW ModEnd-Origin
  DB "FR_LIM EQU ",0
  DW FORLIM-Origin
  DB "FR_CON EQU ",0
  DW FORCONST-Origin
  DB "FR_PSH EQU ",0
  DW FORPUSH-Origin
  DB "FR_PSI EQU ",0
  DW FORPUSHI-Origin
  DB "FR_PSW EQU ",0
  DW FORPUSHW-Origin
  DB "FR_NXT EQU ",0
  DW FORNEXT-Origin
  DW $-Exports
  DB $FE
