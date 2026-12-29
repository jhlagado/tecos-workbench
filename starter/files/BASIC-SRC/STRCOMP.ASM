; String assignment's binding and the
; literal store. A string variable's
; cell is a three-byte descriptor, the
; length and then a pointer to the
; bytes. A literal's bytes stay in the
; program image, so its store does not
; allocate.

; The GEN routines emit code
; through emit, wordOut, emitW and emits
; (RST 1, 2, 6 and 3). Each advances POS
; and the output record, and a full
; record is written through the BDOS, so
; IX, IY and the alternate registers may
; change. Pass 1 writes nothing, and its
; cell addresses are still zero, but
; every sequence has the same length in
; both passes, so the layout agrees.

; Scan the quoted literal at HL: set
; LITPTR to its first byte, LITLEN to
; its length, and return HL after the
; closing quote. A literal left open
; ends with the line, as the reference
; allows. A line holds at most 255
; bytes, so the length fits in B.
; A, B and HL change.

qLit:
  inc hl         ; past the open quote

; The literal's first byte.

  ld (LITPTR),hl
  ld b,0         ; no bytes yet

qlScan:
  ld a,(hl)      ; next source byte
  or a           ; the line's end?
  jr z,qlEnd
  cp 34          ; the closing quote?
  jr z,qlClose
  inc hl         ; part of the literal
  inc b
  jr qlScan

qlClose:
  inc hl         ; past the quote

qlEnd:
  ld a,b         ; the byte count
  ld (LITLEN),a
  ret

; Compile an assignment, with HL at the
; target's name, past LET if it is
; written. The target's cell is bound
; first, then pLet compiles it.
; Jumps on to the next statement. Main
; registers change.

tryLet:
  ld (ARSTART),hl
  call nameKs    ; A = the target kind
  ld (TARGTYPE),a
  ld a,(hl)      ; a bracket makes it
  cp '('         ; an array element
  jp z,tryArLet
  cp $B2         ; the = token
  jp nz,synErr
  ld a,(TARGTYPE)
  call vCell     ; DE = the target cell
  ld (TARGCELL),de
  inc hl         ; past =
  rst $20

; The value's source.

  ld (XPSOURCE),hl
  jp pLet        ; the pipeline

; Emit a store of the literal at LITPTR,
; LITLEN bytes long, into the cell at
; TARGCELL: fourteen bytes of code, then
; the literal's bytes, which the code
; jumps over. An empty literal stores a
; zero pointer. A literal past the top
; of memory is capacity. Main registers
; change.

genStore:
  ld de,13       ; 13 with JR, 14 with JP
  ld a,(LITLEN)
  or a           ; 128 or more?
  jp p,.gs13
  inc de

.gs13:
  ld hl,(POS)    ; this code's address
  add hl,de      ; literal's bytes
  jp c,capacity
  ld (STRADDR),hl
  ld a,$3E       ; LD A,length
  rst $08
  ld a,(LITLEN)  ; the length
  rst $08
  ld a,$32       ; LD (target len),A
  ld de,(TARGCELL)
  rst $28

; Where the literal's bytes will be.

  ld de,(STRADDR)
  ld a,(LITLEN)
  or a           ; empty?
  jr nz,vStrPtr
  ld de,0        ; then no pointer

vStrPtr:
  call ldHlw     ; LD HL,literal
  ld a,$22       ; LD (target ptr),HL
  ld de,(TARGCELL)
  inc de         ; after the length
  rst $28
  jp litJp       ; JR/JP past the bytes
