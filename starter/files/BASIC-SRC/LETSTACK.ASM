; Push A on the compile-time stack.
; Main registers but BC change.

fPush:
  push af        ; the entry
  ld a,(RGPOS)   ; the depth
  ld hl,RGSTART  ; its place
  call rgIdx
  ld a,(RGPOS)   ; the depth
  inc a          ; one more
  ld (RGPOS),a
  pop af         ; the entry
  ld (hl),a      ; stored
  ret

; Pop A from the compile-time stack.
; HL changes.

fPop:
  ld a,(RGPOS)   ; the depth
  dec a          ; one less
  ld (RGPOS),a
  ld hl,RGSTART  ; the top
  call rgIdx
  ld a,(hl)      ; the entry
  ret

; Z when entry A is an f32 load of the
; target: their names' keys match, the
; target's at ARSTART. Cells are not
; final until pass 2. Main registers
; change.

fSelf:
  bit 7,a        ; a temporary?
  ret nz         ; NZ
  push af        ; the record
  rst $10      ; its operation
  cp RG_FVAR     ; an f32 variable?
  pop bc         ; B = the record
  ret nz         ; no
  ld a,b         ; the record
  call rgRec     ; HL at it
  inc hl         ; its word
  ld a,(hl)      ; the low byte
  inc hl         ; the high
  ld h,(hl)
  ld l,a         ; HL = its name
  call nameKey   ; DE = its key
  push de        ; kept
  ld hl,(ARSTART)   ; the target's name
  call nameKey   ; DE = its key
  pop hl         ; the operand's
  or a
  sbc hl,de      ; the same?
  ret            ; Z if so

; Put entry A, at stack place RGPOS,
; in temporary k, that place, and
; return A = k. A temporary is there
; already. Main registers change.

fLeft:
  ld b,a         ; the entry
  ld a,(RGPOS)   ; its place, k
  bit 7,b        ; a temporary?
  ret nz         ; Tk already
  push af        ; k
  ld c,a         ; k
  ld a,b         ; the record
  call fMat      ; into Tk
  pop af         ; k
  ret

; DE = the address of entry A for a
; right operand at place B: an f32
; variable's cell, a temporary's, or
; else temporary B, where it is put.
; Main registers change.

fAddr:
  bit 7,a        ; a temporary?
  jr nz,.fatm
  push af        ; the record
  push bc        ; the place
  rst $10      ; its operation
  cp RG_FVAR     ; an f32 variable?
  pop bc         ; the place
  jr nz,.famat   ; no: put it in TB
  pop af         ; the record
  jp rgCell      ; DE = its cell

.famat:
  pop af         ; the record
  ld c,b         ; place B
  push bc        ; kept
  call fMat      ; into TB
  pop bc         ; the place
  ld a,b         ; TB
  jr fTAddr      ; its address

.fatm:
  and $3F        ; k

; DE = the address of temporary A, slot
; XPSBASE + A's payload, and the arena
; reserved to hold it: the peak kept in
; XPMAXALL, which only pass 1 may
; raise, or in a DEF body, whose region
; starts at XPSBASE, in FNPEAK. A, C
; and HL change.

fTAddr:
  push af        ; k
  inc a          ; places used
  ld c,a
  ld hl,FNPEAK   ; a body's peak
  ld a,(FNMODE)
  or a           ; in a DEF body?
  jr nz,.ftmx
  ld hl,XPMAXALL    ; the arena's

.ftmx:
  ld a,(hl)      ; enough?
  cp c
  jr nc,.fta1    ; yes
  ld (hl),c      ; the new peak
  ld a,(FNMODE)  ; a body's grows
  or a           ; freely
  jr nz,.fta1
  ld a,(PASS)    ; only pass 1 lays
  dec a          ; out the arena
  jp nz,changed

.fta1:
  pop af         ; k
  ld hl,XPSBASE  ; from the region's
  add a,(hl)     ; base
  jp fbSlot

; Emit LD HL,Tk for temporary A. Main
; registers change.

fLdHl:
  call fTAddr    ; DE = Tk
  ld a,$21       ; LD HL,Tk
  jp emitW

; Put record A's value in temporary C:
; an f32 variable copied, an integer's
; or REG's word promoted with LD
; HL,cell, LD DE,Tk and CALL I16F32, a
; literal's f32 bytes stored. Main
; registers change.

fMat:
  ld b,a         ; the record
  push bc        ; kept
  rst $10      ; its operation
  pop bc
  cp RG_FVAR     ; an f32 variable?
  jp z,.fmv
  cp RG_LOAD     ; an integer?
  jp z,.fmi
  cp RG_REG      ; REG's word?
  jp z,.fmi
  cp RG_SVAR     ; a string variable?
  jr z,.fms
  cp RG_SLIT     ; a string literal?
  jr z,.fms
  push af        ; the operation
  ld a,c         ; Tk
  push bc        ; kept
  call fTAddr    ; DE = Tk
  pop bc         ; B = the record
  pop af         ; the operation
  push de        ; Tk
  push af        ; the operation
  ld a,b         ; the record
  call rgValA    ; DE = its word
  pop af         ; the operation
  cp RG_CONST    ; a word literal?
  jr nz,.fmp     ; no: RGPOOL's
  call rgWtoF    ; DE:HL = its f32
  push de        ; the high word
  ex de,hl       ; DE = the low word
  jr .fmlo

.fmp:
  ld a,e         ; its number
  add a,a        ; 4 bytes each
  add a,a
  ld hl,RGPOOL   ; its f32 bytes
  call rgIdx
  ld e,(hl)      ; the low word
  inc hl
  ld d,(hl)
  inc hl
  ld c,(hl)      ; the high word
  inc hl
  ld b,(hl)
  push bc        ; kept

.fmlo:
  ld a,$21       ; LD HL,low word
  rst $28
  pop de         ; the high word
  pop hl         ; Tk
  push de        ; the high word
  ex de,hl       ; DE = Tk
  push de
  ld a,$22       ; LD (Tk),HL
  rst $28
  pop hl         ; Tk
  pop de         ; the high word
  inc hl         ; Tk + 2
  inc hl
  push hl
  ld a,$21       ; LD HL,high word
  rst $28
  pop de         ; Tk + 2
  ld a,$22       ; LD (Tk+2),HL
  jp emitW

; A string variable's descriptor: LD
; HL,cell, LD DE,Tk, LD BC,3, LDIR.

.fms:
  push bc        ; C = k
  ld a,c         ; Tk
  call fTAddr    ; DE = Tk
  pop bc
  ld a,b         ; the record
  jp fSLeaf      ; stored there

.fmv:
  push bc        ; C = k
  ld a,b         ; the record
  call rgCell    ; DE = its cell
  pop bc         ; k
  push de        ; the cell
  ld a,c         ; Tk
  call fTAddr    ; DE = Tk
  ex de,hl       ; HL = Tk
  pop de         ; the cell
  jp fCopy       ; cell to Tk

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
  rst $28
  pop bc         ; k
  ld a,c         ; Tk
  call fTAddr    ; DE = Tk
  ld a,$11       ; LD DE,Tk
  rst $28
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
  rst $10      ; its operation
  cp RG_SLIT     ; a literal?
  pop de         ; the place
  jr z,.slit
  pop af         ; the record
  push de        ; the place
  call rgCell    ; DE = its cell
  ld a,$21       ; LD HL,cell
  rst $28
  pop de         ; LD DE,place
  ld a,$11
  rst $28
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
  rst $28
  pop de         ; the source
  pop hl         ; the destination
  push de
  push hl
  ex de,hl       ; DE = destination
  ld a,$22       ; LD (dest),HL
  rst $28
  pop hl         ; the destination
  pop de         ; the source
  inc de         ; their high words
  inc de
  inc hl
  inc hl
  push hl        ; the destination's
  ld a,$2A       ; LD HL,(source+2)
  rst $28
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
  rst $28
  ld a,(RGI)     ; this record
  rst $10      ; its operation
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