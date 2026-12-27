; STR$: an integer variable is shown by
; the integer printer, LD HL,(cell),
; CALL it, DEC B; else the f32 in Tp
; by the formatter, LD HL,Tp, CALL it;
; then LD DE,Tp and CALL ST_MAKE. The
; places are tagged first, as the text
; comes back in HL.

fsStr:
  call fTags     ; the places below p
  ld a,(RGPOS)   ; the argument
  ld hl,RGSTART
  call rgIdx
  ld a,(hl)
  bit 7,a        ; a temporary?
  jr nz,.srf
  push af
  rst $10      ; an integer variable?
  cp RG_LOAD
  pop bc
  jr nz,.srf2
  ld a,b         ; its cell
  call rgCell
  ld a,$2A       ; LD HL,(cell)
  rst $28
  ld a,1         ; the printer
  ld (MODIPR),a
  ld de,(NOUTIPR)   ; CALL it
  ld a,$CD
  rst $28
  ld a,$05       ; DEC B
  rst $08
  jr fsMake

.srf2:
  ld a,b         ; the record

.srf:
  call fLeft     ; the f32 in Tp
  call fsHlP     ; LD HL,Tp
  ld a,1         ; the formatter
  ld (MODNUM),a
  ld de,(NOUTFMT)   ; CALL it
  ld a,$CD
  rst $28

; The text at HL, B bytes, made the
; string at p, the places tagged: LD
; DE,Tp, CALL ST_MAKE.

fsMake:
  ld a,(RGPOS)   ; LD DE,Tp
  call fTAddr
  ld a,$11
  rst $28
  ld de,SR_MAKE  ; CALL ST_MAKE
  call fsCall
  jp fsPush      ; a string at p

; HEX$: the f32 in Tp, LD HL,Tp, CALL
; F32HEX, then ST_MAKE as STR$.

fsHex:
  call fsNArg    ; into Tp
  call fTags     ; the places below p
  call fsHlP     ; LD HL,Tp
  call intHooks  ; the conversions
  ld hl,(NOUTI16)   ; CALL F32HEX
  ld de,I6_HEX
  call callRel
  jr fsMake

; PEEK: the address in Tp made a word,
; LD HL,Tp, LD D,H, LD E,L, CALL
; F32ADR, then LD HL,(Tp), LD A,(HL)
; and the byte made the number at p.

fsPeek:
  call fsNArg    ; into Tp
  call intHooks  ; the conversions
  call fsHlP     ; LD HL,Tp
  rst $18        ; LD D,H: LD E,L
  DB 2,$54,$5D
  ld de,I6_ADR   ; CALL F32ADR
  call i16Call
  ld a,(RGPOS)   ; LD HL,(Tp)
  call fTAddr
  ld a,$2A
  rst $28
  ld a,$7E       ; LD A,(HL)
  rst $08

; The byte in A made the number at p:
; LD HL,Tp, CALL ST_BYT.

fsByte:
  call fsHlP     ; LD HL,Tp

; The byte in A made the f32 at HL, Tp:
; CALL ST_BYT.

fsByHl:
  ld de,SR_BYT   ; CALL ST_BYT
  call fsCall
  jp fsNum       ; a number at p

; INP: the port a checked byte in Tp,
; LD HL,Tp, LD C,(HL), IN A,(C).

fsInp:
  call fsHlP     ; LD HL,Tp
  rst $18        ; LD C,(HL): IN A,(C)
  DB 3,$4E,$ED,$78
  jr fsByHl      ; the byte

; POS: PRINT's column, LD A,(column);
; its argument is not used.

fsPos:
  ld a,$3A       ; LD A,(column)
  ld de,RT_COL
  call emitRt
  jr fsByte      ; the byte

; FRE: the bytes between the arrays and
; the strings, LD HL,(low), LD
; DE,(end), OR A, SBC HL,DE, LD DE,Tp,
; CALL GOWRDF; its argument is not
; used.

fsFre:
  ld a,$2A       ; LD HL,(string low)
  ld de,RT_CTX+12
  call emitRt
  rst $18        ; LD DE,(array end)
  DB 2,$ED,$5B
  ld de,RT_CTX+10
  call rtWord
  rst $18        ; OR A: SBC HL,DE
  DB 3,$B7,$ED,$52
  ld de,GOWRDF   ; the word as f32

; LD DE,Tp, then CALL the transfer
; module's entry DE: a number at p.

fsGoDe:
  push de        ; the entry
  ld a,(RGPOS)   ; LD DE,Tp
  call fTAddr
  ld a,$11
  rst $28
  pop de         ; CALL the entry
  ld a,$CD
  call emitGo
  jp fsNum       ; a number at p

; ERR and ERL, token E: the last
; trapped error's number or line.

fsErr:
  ld a,e         ; the token
  ld de,GOERRF   ; ERR's
  cp $D3
  jr z,fsGoDe
  ld de,GOERLF   ; ERL's
  jr fsGoDe

; VARPTR: a variable's cell, LD
; HL,cell, LD (Tp+2),HL, or an
; element's address already there,
; then the word made the number at p,
; LD HL,Tp+2, LD DE,Tp, CALL I16F32.

fsVar:
  ld a,(RGPOS)   ; its entry
  ld hl,RGSTART
  call rgIdx
  ld a,(hl)
  push af        ; the entry
  ld a,(RGPOS)   ; Tp + 2
  call fTAddr
  inc de
  inc de
  pop af
  push de        ; Tp + 2
  bit 7,a        ; an element's?
  jr nz,.vpw     ; there already
  call rgCell    ; DE = its cell
  ld a,$21       ; LD HL,cell
  rst $28
  pop de         ; LD (Tp+2),HL
  push de
  ld a,$22
  rst $28

.vpw:
  call intHooks  ; the conversions
  pop de         ; LD HL,Tp+2
  ld a,$21
  rst $28
  ld a,(RGPOS)   ; LD DE,Tp
  call fTAddr
  ld a,$11
  rst $28
  ld de,I6_TOF   ; CALL I16F32
  call i16Call
  jp fsNum       ; a number at p

; FN: the argument in Tp, LD HL,cell,
; LD DE,Tp, CALL FN_CALL, which leaves
; the result there.

fsFnc:
  ld a,(RGI)     ; this record
  call rgValA    ; DE = the cell
  push de
  ld hl,RGPOS    ; the argument's
  dec (hl)       ; place, p
  call fsNArg    ; into Tp
  call fbCall
  pop de         ; LD HL,cell
  ld a,$21
  rst $28
  ld a,(RGPOS)   ; LD DE,Tp
  call fTAddr
  ld a,$11
  rst $28
  ld a,1         ; the FN module
  ld (MODFN),a
  ld hl,(NOUTFN)    ; CALL FN_CALL
  ld de,FN_ENT
  call callRel
  jp fsNum       ; a number at p

; The number argument at place p put in
; Tp. Main registers change.

fsNArg:
  ld a,(RGPOS)   ; its entry
  ld hl,RGSTART
  call rgIdx
  ld a,(hl)
  jp fLeft       ; into Tp

; The string argument at place p put in
; Tp. Main registers change.

fsArg0:
  ld a,(RGPOS)   ; its entry
  ld hl,RGSTART
  call rgIdx
  ld a,(hl)
  push hl        ; its place
  call fLeft     ; into Tp
  pop hl
  or $C0         ; a string there now
  ld (hl),a
  ret

; Emit LD HL,Tp. Main registers change.

fsHlP:
  ld a,(RGPOS)   ; Tp
  jp fLdHl

; A byte argument ends: the value at the
; top of the stack made a checked word
; in its place's temporary: a literal
; to 255 stored as one, LD HL,n, LD
; (Tk),HL; else F32I16 on Tk, LD HL,Tk,
; LD D,H, LD E,L, CALL F32I16, then LD
; A,(Tk+1), OR A, JP NZ to ILLEGAL
; QUANTITY. Main registers change.

fByteX:
  call fPop      ; the entry, RGPOS
  bit 7,a        ; a temporary?
  jr nz,.bxv
  push af        ; the record
  rst $10      ; a literal?
  cp RG_CONST
  pop bc
  ld a,b
  jr nz,.bxv     ; no
  call rgValA    ; DE = it
  ld a,d         ; to 255?
  or a
  ld a,b
  jr nz,.bxv     ; no: checked
  ld a,$21       ; LD HL,n
  rst $28
  ld a,(RGPOS)   ; LD (Tk),HL
  call fTAddr
  ld a,$22
  rst $28
  jp fsNum       ; a number at k

.bxv:
  call fLeft     ; the f32 in Tk
  call intHooks  ; the conversions
  call fsHlP     ; LD HL,Tk
  rst $18        ; LD D,H: LD E,L
  DB 2,$54,$5D
  ld de,I6_TOI   ; CALL F32I16
  call i16Call
  ld a,(RGPOS)   ; LD A,(Tk+1)
  call fTAddr
  inc de
  ld a,$3A
  rst $28
  rst $18        ; OR A: JP NZ,hook
  DB 2,$B7,$C2
  ld de,(NOUTERR)
  call wordOut
  jp fsNum       ; a number at k
