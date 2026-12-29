; Raw DEFLATE. Caller supplies WINDOW,
; WRAP, getByte and putByte. Keep the
; ring at 3000h through AFFFh. Both
; callbacks preserve BC, DE, HL and IX.
; Carry reports a failed byte transfer
; or a rejected stream on return.

inflate:
  ld (saved),sp
  ld hl,WINDOW
  ld (cursor),hl
  ld hl,0
  ld (valid),hl
  ld a,1
  ld (bits),a

block:
  call getBit
  sbc a,a
  ld (final),a
  ld b,2
  call field
  or a
  jr z,stored
  dec a
  jr z,fixed
  dec a
  jr nz,fail
  call dynamic
  jp tables

finish:
  ld a,(final)
  or a           ; Success clears carry.
  jr z,block
  ret

fail:
  ld sp,(saved)
  scf
  ret

; Stored blocks start at a byte
; boundary with LEN and its complement.

stored:
  ld a,1
  ld (bits),a
  call read
  ld c,a
  call read
  ld b,a
  call read
  cpl
  cp c
  jr nz,fail
  call read
  cpl
  cp b
  jr nz,fail
.more:
  ld a,b
  or c
  jr z,finish
  call read
  call emit
  dec bc
  jr .more

; Fill the combined width vector.
; Include the two reserved symbols
; in each fixed alphabet.

fixed:
  ld hl,widths
  ld b,144
  ld a,8
  call fill
  ld b,112
  ld a,9
  call fill
  ld b,24
  ld a,7
  call fill
  ld b,8
  ld a,8
  call fill
  ld b,32
  ld a,5
  call fill
  ld hl,288
  ld (nlit),hl
  ld hl,32
  ld (ndist),hl

tables:
  ld a,(endWidth)
  or a           ; End code required.
  jp z,fail
  ld hl,widths
  ld bc,(nlit)
  ld de,litList
  ld ix,litTab
  call build
  ld hl,widths
  ld bc,(nlit)
  add hl,bc
  ld bc,(ndist)
  ld de,disList
  ld ix,disTab
  call build

symbol:
  ld ix,litTab
  call decode
  ld a,h
  or a
  jr nz,match
  ld a,l
  call emit
  jr symbol

; Codes 257..285 give lengths.
; Distance cannot exceed the history
; already written in this stream.

match:
  ld a,l
  or a
  jp z,finish
  dec a
  cp 29
  jp nc,fail
  ld de,lenBase
  call expand
  push hl
  ld ix,disTab
  call decode
  ld a,l
  cp 30
  jp nc,fail
  ld de,disBase
  call expand
  ex de,hl
  ld hl,(valid)
  or a
  sbc hl,de
  jp c,fail
  ld hl,(cursor)
  sbc hl,de      ; Carry still clear.
  ld a,h
  sub $30
  and $7F
  add a,$30
  ld h,a
  pop bc

; Read before writing so distance one
; repeats a byte and distance 32768
; copies the oldest byte in the ring.

.copy:
  ld a,(hl)
  call emit
  call advance
  dec bc
  ld a,b
  or c
  jr nz,.copy
  jr symbol

; Each table entry gives a word base
; followed by the number of extra bits.
; Index A at DE. Return value in HL.

expand:
  ld l,a
  ld h,0
  add hl,hl
  ld c,a
  ld b,0
  add hl,bc
  add hl,de
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld b,(hl)
  call field
  add hl,de
  ret

emit:
  push af
  call putByte
  jp c,fail
  pop af
  push hl
  ld hl,(cursor)
  ld (hl),a
  call advance
  ld (cursor),hl
  ld hl,(valid)
  bit 7,h        ; Stop at 32768.
  jr nz,.full
  inc hl
  ld (valid),hl
.full:
  pop hl
  ret

advance:
  inc hl
  ld a,h
  cp WRAP
  ret nz
  ld h,$30
  ret

; Shift a marker behind the input bits.
; When it drops out, reload and move
; bit zero to carry in the same rotate.

getBit:
  ld a,(bits)
  srl a
  jr nz,.have
  call read
  scf
  rra
.have:
  ld (bits),a
  ret

read:
  call getByte
  jp c,fail
  ret

; Read B bits low first into HL.
; A returns the low byte. Preserve DE.

field:
  push de
  ld de,1
  ld hl,0
  ld a,b
  or a
  jr z,.done
.more:
  call getBit
  jr nc,.zero
  add hl,de
.zero:
  sla e
  rl d
  djnz .more
.done:
  pop de
  ld a,l
  ret

fill:
  ld (hl),a
  inc hl
  djnz fill
  ret

; Read the three dynamic counts.
; Decode both width vectors together
; since a run can cross their boundary.

dynamic:
  ld b,5
  call field
  cp 30
  jp nc,fail
  inc hl
  inc h
  ld (nlit),hl
  ld b,5
  call field
  inc hl
  ld (ndist),hl
  ld hl,clWidth
  ld b,19
  xor a
  call fill
  ld b,4
  call field
  add a,4
  ld c,a
  ld de,order
.width:
  ld b,3
  call field
  ld b,a
  ld a,(de)
  inc de
  ld l,a
  ld h,0
  push de
  ld de,clWidth
  add hl,de
  ld (hl),b
  pop de
  dec c
  jr nz,.width

; Use the literal table until all
; widths are known. The width alphabet
; must have a complete tree.

  ld hl,clWidth
  ld bc,19
  ld de,litList
  ld ix,litTab
  call build
  ld a,h
  or l
  jp nz,fail
  ld hl,(nlit)
  ld de,(ndist)
  add hl,de
  ld (left),hl
  ld de,widths
.next:
  push de
  ld ix,litTab
  call decode
  pop de
  ld a,l
  ld c,a
  ld b,1
  cp 16
  jr c,.run
  jr nz,.zeros
  ld hl,widths
  or a
  sbc hl,de
  jp z,fail      ; No previous width.
  dec de
  ld a,(de)
  inc de
  ld c,a
  ld b,2
  jr .short
.zeros:
  ld c,0
  ld b,3
  cp 17
  jr z,.short
  ld b,7
  call field
  add a,11
  jr .count
.short:
  call field
  add a,3
.count:
  ld b,a
.run:
  ld a,c
  ld c,b
  ld b,0
  ld hl,(left)
  or a
  sbc hl,bc
  jp c,fail
  ld (left),hl
  push hl
  ex de,hl
  ld b,c
  call fill
  ex de,hl
  pop hl
  ld a,h
  or l
  jr nz,.next
  ret

; Build canonical tables from BC widths
; at HL. For each depth store a count
; and a pointer at IX. Append symbols
; in their original order to DE.
;
; The number of free codes doubles at
; each depth before taking out leaves.
; A borrow means over-subscription.

build:
  ld (vector),hl
  ld (size),bc
  ld (start),de
  ld hl,1
  ld (free),hl
  ld a,1
.depth:
  ld (ix+2),e
  ld (ix+3),d
  ld hl,(vector)
  ld bc,0
  push af
.scan:
  cp (hl)
  jr nz,.skip
  push af
  ld a,c
  ld (de),a
  inc de
  ld a,b
  ld (de),a
  inc de
  pop af
.skip:
  inc hl
  inc bc
  push hl
  ld hl,(size)
  or a
  sbc hl,bc
  pop hl
  jr nz,.scan

; Two bytes per symbol in this list.

  ld c,(ix+2)
  ld b,(ix+3)
  ld h,d
  ld l,e
  or a
  sbc hl,bc
  srl h
  rr l
  ld (ix+0),l
  ld (ix+1),h
  ld b,h
  ld c,l
  ld hl,(free)
  add hl,hl
  or a
  sbc hl,bc
  jp c,fail
  ld (free),hl
  ld bc,4
  add ix,bc
  pop af
  inc a
  cp 16
  jr nz,.depth

; Apart from complete trees, allow
; a single one-bit code or an empty
; alphabet. Decode rejects unused paths.
; Return the remaining capacity in HL.

  ld a,h
  or l
  ret z
  push hl
  ld hl,(start)
  ex de,hl
  or a
  sbc hl,de
  pop de
  jr z,.empty
  ld a,d
  cp $40
  jp nz,fail
  ld a,e
  or a
  jp nz,fail
  dec hl
  dec hl
  ld a,h
  or l
  jp nz,fail
.empty:
  ex de,hl
  ret

; Read a canonical code high bit first.
; HL counts past the first code of the
; current depth. Remove shorter codes
; before appending the next bit.

decode:
  ld hl,0
  ld b,15
.more:
  call getBit
  adc hl,hl
  ld e,(ix+0)
  ld d,(ix+1)
  sbc hl,de      ; At most 15 bits.
  jr c,.found
  inc ix
  inc ix
  inc ix
  inc ix
  djnz .more
  jp fail
.found:
  add hl,de
  add hl,hl
  ld e,(ix+2)
  ld d,(ix+3)
  add hl,de
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ret

constant:
order:    DB    16,17,18,0,8,7,9
          DB    6,10,5,11,4,12
          DB    3,13,2,14,1,15

; Base low, base high, extra bit count.

lenBase:
          DB    3,0,0,4,0,0,5,0,0
          DB    6,0,0,7,0,0,8,0,0
          DB    9,0,0,10,0,0
          DB    11,0,1,13,0,1
          DB    15,0,1,17,0,1
          DB    19,0,2,23,0,2
          DB    27,0,2,31,0,2
          DB    35,0,3,43,0,3
          DB    51,0,3,59,0,3
          DB    67,0,4,83,0,4
          DB    99,0,4,115,0,4
          DB    131,0,5,163,0,5
          DB    195,0,5,227,0,5
          DB    2,1,0
disBase:
          DB    1,0,0,2,0,0
          DB    3,0,0,4,0,0
          DB    5,0,1,7,0,1
          DB    9,0,2,13,0,2
          DB    17,0,3,25,0,3
          DB    33,0,4,49,0,4
          DB    65,0,5,97,0,5
          DB    129,0,6,193,0,6
          DB    1,1,7,129,1,7
          DB    1,2,8,1,3,8
          DB    1,4,9,1,6,9
          DB    1,8,10,1,12,10
          DB    1,16,11,1,24,11
          DB    1,32,12,1,48,12
          DB    1,64,13,1,96,13

; Decoder workspace follows the image.
scratch:
saved     EQU   scratch
cursor    EQU   saved+2
valid     EQU   cursor+2
bits      EQU   valid+2
final     EQU   bits+1
nlit      EQU   final+1
ndist     EQU   nlit+2
left      EQU   ndist+2
vector    EQU   left+2
size      EQU   vector+2
start     EQU   size+2
free      EQU   start+2
clWidth   EQU   free+2
widths    EQU   clWidth+19
endWidth  EQU   widths+256
litTab    EQU   endWidth+64
disTab    EQU   litTab+60
litList   EQU   disTab+60
disList   EQU   litList+576
limit     EQU   disList+64
