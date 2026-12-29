; Reading a variable's name and
; interning its folded spelling in the
; name pool between COMEND and SBase.
; A name starts with a letter and
; continues with letters, digits and
; underscores up to 16 characters;
; longer names raise longErr without
; truncating. Each
; distinct folded spelling is stored
; once in [COMEND, SBase) as a length
; byte followed by its uppercase bytes,
; and its stable pool address is
; returned in DE.

; Read the name at HL, after any spaces,
; in a zero-ended line. Return carry
; clear, with DE its pool address, A its
; kind (0 f32, 1 integer, 2 string) and
; HL at the next byte after spaces. With
; no $ or %, the kind is DEFTAB's for
; its first letter, as defInt and the
; like set it. A first byte that is not
; a letter gives A=3 and carry set, with
; HL left at it. The source is not
; changed. AF, DE and HL change.

nameBad:
  ld a,3         ; not a name
  scf
  ret

; Scan an identifier at HL into NmBuf,
; returning C = length, 1 to 16, carry
; clear and HL
; right after the identifier. Non-letter
; returns A = 3, carry set. Shared with
; fbFnKey.

nmScan:
  call spaces
  call upper     ; the first character
  cp 'A'         ; names start with a
  jr c,nameBad   ; letter
  cp 'Z'+1
  jr nc,nameBad
  ld de,NmBuf
  ld (de),a      ; first letter (upper)
  inc de
  ld b,1         ; length so far

nmSym:
  inc hl
  ld a,(hl)
  call upper
  call isIdent   ; letter, digit or _
  jr nc,nmScOk
  ld c,a         ; keep folded char
  ld a,b
  cp 16          ; already 16 chars?
  jp nc,longErr  ; 17th char refused
  ld a,c
  ld (de),a
  inc de
  inc b
  jr nmSym

nmScOk:
  ld c,b         ; C = name length
  or a           ; carry clear
  ret

nameKey:
  push bc        ; preserve caller's BC
  call nmScan    ; C = len, NmBuf filled
  jr nc,nmSuffix
  pop bc
  ret            ; A = 3, carry set

nmSuffix:
  ld a,(hl)
  cp '$'         ; a string
  jr z,nmString
  cp '%'         ; an integer
  jr z,nmInt

; No suffix: skip trailing spaces and
; take the default for the first letter
; from DEFTAB.

  call spaces
  ld a,(NmBuf)   ; first letter A..Z
  sub 'A'
  ld e,a
  ld d,0
  push hl        ; save source cursor
  ld hl,DEFTAB
  add hl,de      ; its entry
  ld a,(hl)      ; its kind
  pop hl
  jr nmIntern

nmString:
  inc hl         ; past the $
  call spaces
  ld a,2         ; a string
  jr nmIntern

nmInt:
  inc hl         ; past the %
  call spaces
  ld a,1         ; an integer
  jr nmIntern

; Read the label at HL, a letter, and
; intern it. It takes no suffix. Return
; DE its pool address and HL after it.
; AF changes.

lbKey:
  push bc        ; nmIntern pops it
  call nmScan    ; C = len, NmBuf filled
  xor a

; Look up NmBuf[0..C-1] in the name pool
; [COMEND, SBase), or append it in pass
; 1 by shifting [SBase, Send) up.

nmIntern:
  push hl        ; save source cursor
  push af        ; save kind
  ld a,c
  ld (NmLen),a
  ld hl,COMEND

nmFind:
  ld de,(SBase)
  push hl
  or a
  sbc hl,de      ; reached SBase?
  pop hl
  jr nc,nmAdd    ; absent
  ld a,(hl)      ; entry length
  cp c           ; same length?
  jr nz,nmSkip
  push hl        ; entry start
  inc hl         ; first char in pool
  ld de,NmBuf
  ld b,c         ; bytes to compare

nmCmp:
  ld a,(de)
  cp (hl)
  jr nz,nmDiff
  inc de
  inc hl
  djnz nmCmp
  pop de         ; DE = entry address
  jr nmDone

nmDiff:
  pop hl         ; entry start
  ld a,(hl)      ; entry length

nmSkip:
  inc a          ; length + len byte
  add a,l
  ld l,a
  jr nc,nmFind
  inc h
  jr nmFind

; Pass 1 opens room at SBase by shifting
; the symbol arena [SBase, Send) up by
; NmLen + 1 bytes. Pass 2 must find
; every name already in the pool.

nmAdd:
  ld a,(PASS)
  cp 1
  jp nz,changed
  ld a,c
  inc a          ; N = len + 1 (2..17)
  ld c,a
  ld b,0         ; BC = N
  ld hl,(Send)
  add hl,bc      ; new Send
  jp c,capacity
  ex de,hl       ; DE = new Send
  ld hl,(SLimit)
  or a
  sbc hl,de      ; fits below SLimit?
  jp c,capacity
  push de        ; save new Send
  ld hl,(Send)
  ld de,(SBase)
  or a
  sbc hl,de      ; symbol bytes to move
  ld a,h
  or l
  jr z,nmWrite
  ld b,h
  ld c,l         ; BC = move count
  pop de         ; DE = new Send
  push de        ; keep new Send
  dec de         ; dest = new Send - 1
  ld hl,(Send)
  dec hl         ; src = old Send - 1
  lddr           ; shift arena up

nmWrite:
  pop hl         ; new Send
  ld (Send),hl
  ld de,(SBase)  ; old SBase = new entry
  push de        ; return value
  ld hl,NmLen    ; length byte then chars
  ld c,(hl)
  inc c          ; len + 1 bytes
  ld b,0
  ldir           ; copy len + spelling
  ld (SBase),de  ; new SBase
  pop de         ; DE = entry address

nmDone:
  pop af         ; A = kind
  pop hl         ; HL = source cursor
  pop bc         ; restore caller's BC
  or a           ; carry clear
  ret

; Set carry when A is an upper case
; letter, a digit or an underscore,
; which can continue a name. Only the
; flags change.

isIdent:
  cp '_'
  jr z,nmIdYes
  cp '0'
  jr c,nmNotDig
  cp '9'+1
  ret c          ; a digit

nmNotDig:
  cp 'A'
  jr c,nmNotChr
  cp 'Z'+1       ; carry for A to Z
  ret

nmNotChr:
  or a           ; neither: carry clear
  ret

nmIdYes:
  scf
  ret
