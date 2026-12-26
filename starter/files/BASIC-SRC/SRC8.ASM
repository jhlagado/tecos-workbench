csZero:
  xor a          ; a zero byte
  rst $08
  djnz csZero
  ld hl,(POS)    ; the block's end
  ld de,(CSBASE)
  or a
  sbc hl,de      ; its whole size
  ld de,CSLEN
  sbc hl,de      ; as laid out above?
  ret z
  jp changed

; The argument registers: the name, the
; offset of its word or byte, the kind,
; 0 byte and 1 word, and its mask bit.

CArgTab:  DB    "A ",CTA,0,1
          DB    "B ",CTBC+1,0,2
          DB    "C ",CTBC,0,2
          DB    "D ",CTDE+1,0,4
          DB    "E ",CTDE,0,4
          DB    "H ",CTHL+1,0,8
          DB    "L ",CTHL,0,8
          DB    "BC",CTBC,1,2
          DB    "DE",CTDE,1,4
          DB    "HL",CTHL,1,8
          DB    0

; The result registers: the name, the
; offset, the kind, 0 byte, 1 word and
; 2 the carry, and a spare byte.

CRegTab:  DB    "A ",CRAF+1,0,0
          DB    "F ",CRAF,0,0
          DB    "B ",CRBC+1,0,0
          DB    "C ",CRBC,0,0
          DB    "D ",CRDE+1,0,0
          DB    "E ",CRDE,0,0
          DB    "H ",CRHL+1,0,0
          DB    "L ",CRHL,0,0
          DB    "AF",CRAF,1,0
          DB    "BC",CRBC,1,0
          DB    "DE",CRDE,1,0
          DB    "HL",CRHL,1,0
          DB    "CY",CRAF,2,0
          DB    0

; VARPTR(v): the address of variable v,
; or of an array element, as a signed
; number, -32768 to 32767, as Level II
; gives it. The parser opens VARPTR( as
; a function; a name directly inside it
; comes to xpAVar, and an array's
; element to xpArVp. VPDONE says one
; did, so xpSfVar can refuse any other
; argument.

; Z when the name at HL is the first
; thing inside VARPTR(, looking back
; past spaces for ( and the token. Only
; A changes.
