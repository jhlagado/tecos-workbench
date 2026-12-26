.fmi:
  push af        ; the operation
  push bc        ; C = k
  call intHooks  ; the conversions
  pop bc
  pop af
  push bc
  push af
  ld a,b         ; the record
  call rgValA    ; DE = REG's address
  pop af
  cp RG_REG      ; REG's?
  ld a,b
  call nz,rgCell    ; else DE = the cell
  ld a,$21       ; LD HL,cell
  call emitW
  pop bc         ; k
  ld a,c         ; Tk
  call fTAddr    ; DE = Tk
  ld a,$11       ; LD DE,Tk
  call emitW
  ld de,I6_TOF   ; CALL I16F32
  jp i16Call

; Store string record A, a variable or
; a literal, at DE: LD HL,cell, LD
; DE,place, LD BC,3, LDIR copies a
; variable's descriptor; a literal is
; stored as genStore stores it, its
; bytes after the code, which jumps
; over them. Main registers change.

fSLeaf:
  push af        ; the record
  push de        ; the place
  call rgOp      ; its operation
  cp RG_SLIT     ; a literal?
  pop de         ; the place
  jr z,.slit
  pop af         ; the record
  push de        ; the place
  call rgCell    ; DE = its cell
  ld a,$21       ; LD HL,cell
  call emitW
  pop de         ; LD DE,place
  ld a,$11
  call emitW
  rst $18        ; LD BC,3: LDIR
  DB 5,$01,3,0,$ED,$B0
  ret

.slit:
  ld hl,(TARGCELL)  ; kept
  ld (TARGCELL),de  ; the place
  ex (sp),hl     ; HL = the record
  ld a,h         ; its quote
  call rgValA
  ex de,hl
  call qLit      ; LITPTR, LITLEN
  call genStore  ; stored
  pop hl         ; TARGCELL back
  ld (TARGCELL),hl
  ret

; DE:HL = the f32 of the signed word DE,
; DE its high word: the size shifted up
; until bit 15 is set, the exponent 142
; less the shifts, and the sign. A, B
; and C change.

rgWtoF:
  ld a,d         ; zero?
  or e
  ld h,a         ; then HL = 0
  ld l,a
  ret z          ; and DE = 0
  ld c,0         ; positive so far
  bit 7,d        ; negative?
  jr z,.wfp      ; no
  xor a          ; DE = -DE, and
  sub e          ; 8000h for -32768
  ld e,a
  sbc a,a
  sub d
  ld d,a
  ld c,$80       ; the sign

.wfp:
  ld b,142       ; bit 15's exponent

.wfl:
  bit 7,d        ; normalised?
  jr nz,.wfn     ; yes
  sla e          ; one up
  rl d
  dec b          ; one lower
  jr .wfl

.wfn:
  ld h,e         ; byte 1
  ld l,0         ; byte 0
  ld a,d         ; the top bits
  and $7F        ; but the hidden one
  srl b          ; the exponent's low
  jr nc,.wfe     ; bit goes in bit 7
  or $80

.wfe:
  ld e,a         ; byte 2
  ld a,b         ; byte 3
  or c           ; with the sign
  ld d,a
  ret

; Emit the copy of the f32 at DE to HL:
; LD HL,(DE), LD (HL),HL, LD HL,(DE+2),
; LD (HL+2),HL. Main registers change.

fCopy:
  push hl        ; the destination
  push de        ; the source
  ld a,$2A       ; LD HL,(source)
  call emitW
  pop de         ; the source
  pop hl         ; the destination
  push de
  push hl
  ex de,hl       ; DE = destination
  ld a,$22       ; LD (dest),HL
  call emitW
  pop hl         ; the destination
  pop de         ; the source
  inc de         ; their high words
  inc de
  inc hl
  inc hl
  push hl        ; the destination's
  ld a,$2A       ; LD HL,(source+2)
  call emitW
  pop de         ; the destination's
  ld a,$22       ; LD (dest+2),HL
  jp emitW

; Emit the call of function E on the
; value at HL: SGN and ABS by the unary
; helper with LD A,2 or 1, INT by the
; floor, SQR to ATN, and RND, by the
; maths module with LD A,n. Main
; registers change.

fFun:
  ld a,e         ; the token
  cp $B5         ; INT?
  jr z,.ffint
  cp $B7         ; SGN or ABS?
  jr nc,.ffmf    ; no: maths
  push af        ; the token
  ld a,2         ; the unary helper
  call xpSelect
  pop af
  cp $B4         ; SGN is 2
  ld e,2
  jr z,.ffu
  dec e          ; ABS is 1

.ffu:
  ld a,$3E       ; LD A,n
  rst $08
  ld a,e
  rst $08
  ld a,$CD       ; CALL the helper
  ld de,(NOUTUNA)
  jp emitW

.ffint:
  ld a,8         ; the floor
  call xpSelect
  ld a,$CD       ; CALL the floor
  ld de,(NOUTFLO)
  jp emitW

.ffmf:
  sub $BA        ; n, SQR 0 to ATN 7
  ld (XPHSEL),a
  cp 1           ; RND alone
  jr nz,.ffm1
  call rndUse
  jr .ffm2

.ffm1:
  call mfUse     ; the maths module

.ffm2:
  ld de,MF_ENT   ; LD A,n: CALL it
  jp mfCallA

; Emit LD DE,right, LD A,n for record
; RGI's operation, and CALL the binary
; helper; for ^, CALL MF_POW. Main
; registers change.

fOper:
  ld a,$11       ; LD DE,right
  call emitW
  ld a,(RGI)     ; this record
  call rgOp      ; its operation
  cp RG_FPOW     ; ^?
  jr nz,.fob
  call mfUse     ; the maths module
  ld hl,(NOUTMF)
  ld de,MF_PWR
  jp callRel     ; CALL MF_POW

.fob:
  cp RG_REL      ; a relation?
  jr nz,.foa
  ld a,16        ; the comparison
  call xpSelect
  ld a,(RGI)     ; this record
  call rgValA    ; E = its mask
  ld hl,(NOUTCMP)   ; F32CMP
  jr .fohl

.foa:
  cp RG_AND      ; AND, OR, XOR?
  jr c,.foi
  cp RG_XOR+1
  jr nc,.foi
  sub RG_AND-1   ; 1, 2, 3
  push af        ; n
  ld a,32+8      ; logic and floor
  call xpSelect
  pop de         ; D = n
  ld e,d         ; n
  ld hl,(NOUTLOG)   ; F32LOG
  jr .fohl

.foi:
  cp RG_IDIV     ; \ is 0
  ld e,0
  jr z,.fodm
  cp RG_MOD      ; MOD is 1
  jr nz,.fof
  inc e

; \ and MOD: LD A,n, CALL F32IDM and JP
; C to the DIVISION BY ZERO hook.

.fodm:
  push de        ; n
  ld a,64+8+4    ; conversions, floor
  call xpSelect
  ld a,1         ; and the hooks
  ld (MODIDIV),a
  pop de         ; n
  ld a,$3E       ; LD A,n
  rst $08
  ld a,e         ; n
  rst $08
  ld hl,(NOUTI16)   ; the conversions
  ld de,I6_IDM
  call callRel   ; CALL F32IDM
  ld a,$DA       ; JP C,hook
  ld de,(NOUTDIV)
  jp emitW

; LD A,E and CALL HL.

.fohl:
  ld a,$3E       ; LD A,n
  rst $08
  ld a,e
  rst $08
  ex de,hl       ; the helper
  ld a,$CD       ; CALL it
  jp emitW

.fof:
  sub RG_ADD     ; + 0, - 1, * 2
  cp 3           ; or /?
  jr c,.fo1
  ld a,3         ; / is 3

.fo1:
  ld e,a         ; n
  ld a,$3E       ; LD A,n
  rst $08
  ld a,e
  rst $08
  ld a,1         ; the arithmetic
  call xpSelect  ; core
  ld a,$CD       ; CALL the helper
  ld de,(NOUTBIN)
  jp emitW

; Emit a CALL of the conversion module's
; entry at offset DE. BC survives; A, DE
; and HL change.

i16Call:
  ld hl,(NOUTI16)
  jp callRel     ; relocated entry
