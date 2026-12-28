; CMDR's directory table, included by
; cmdr.asm: adding entries, finding
; names and reaching files and marks.

; B zeros at HL, 256 for B=0.

zero:
  ld (hl),0
  inc hl
  djnz zero
  ret

; Directory entry HL into IX's table.
; The name, masked, goes into the next
; free slot. A known name keeps its
; highest end record; a new one keeps
; the slot unless the table is full.

addEnt:
  push hl
  ld de,10       ; to T2
  add hl,de
  bit 7,(hl)     ; SYS: hidden
  pop hl
  ret nz
  push hl
  rst panLd
  ex de,hl       ; HL: the count
  call entAddr   ; the next free slot
  ld (Slot),hl
  ex de,hl       ; DE: the slot
  pop hl
  inc hl         ; past the user
  ld b,11

.key:
  ld a,(hl)
  and $7F        ; no attributes
  ld (de),a
  inc hl
  inc de
  djnz .key
  call recEnd    ; HL at EX, DE record
  ld de,(Slot)
  call findNm
  jr nc,maxRec   ; the same name
  call atCap
  ret c          ; full: dropped
  rst subDE      ; the count again
  push hl
  add hl,hl
  ld de,Links
  add hl,de
  ld (hl),0      ; it ends its chain
  inc hl
  ld (hl),0
  pop hl
  inc hl         ; the new count
  ld (ix+PCNT),l
  ld (ix+PCNT+1),h
  ex de,hl
  ld hl,(Link)
  ld (hl),e      ; file number + 1
  inc hl
  ld (hl),d
  ret

; CY: IX's table is full. HL: its count
; less CAP, DE: -CAP.

atCap:
  rst panLd
  ex de,hl
  ld de,-CAP
  add hl,de
  ret

; The file IX lists by the 11 bytes at
; DE, through the 128 chains built
; by the names' hashes. NC: BC its
; number, HL and DE past the two names.
; CY: none, and (Link) its chain's end.

findNm:
  push de
  ex de,hl
  ld b,11
  xor a

.hash:
  ld c,a
  add a,a
  add a,a
  add a,c        ; times 5
  add a,(hl)     ; plus the byte
  inc hl
  djnz .hash
  pop de
  and $7F
  add a,a        ; a word each
  ld c,a
  ld b,0
  ld hl,Heads
  add hl,bc      ; its chain's head

.walk:
  ld (Link),hl
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a         ; file number + 1
  or h
  scf
  ret z          ; the chain's end
  dec hl
  push hl
  push de
  call sameEnt
  pop bc         ; the name
  jr z,.hit
  ld d,b
  ld e,c
  pop hl
  add hl,hl
  ld bc,Links
  add hl,bc      ; its next link
  jr .walk

.hit:
  pop bc
  ret            ; NC from cp

; The higher of the 24-bit records at
; HL and DE into HL's.

maxRec:
  push hl
  push de
  call less24
  pop hl
  pop de
  ret c          ; DE's was lower
  ld bc,3
  ldir
  ret

; CY: the three bytes at DE are a lower
; number than those at HL.

less24:
  ld b,3
  or a

.sub:
  ld a,(de)
  sbc a,(hl)
  inc hl
  inc de
  djnz .sub
  ret

; HL at an entry's EX. Write its end
; record ((S2&63)*32+(EX&31))*128+RC
; at DE, as SHELL's DIR does.

recEnd:
  push de
  ld a,(hl)
  and $1F
  ld d,a
  ld e,0
  srl d          ; EX bits 1..4
  rr e           ; EX bit 0 at bit 7
  inc hl
  inc hl
  ld a,(hl)
  and $3F        ; S2
  rlca
  rlca
  rlca
  rlca
  ld c,a
  and $F0
  or d
  ld d,a         ; the middle byte
  ld a,c
  and 3
  ld b,a         ; the high byte
  inc hl
  ld a,(hl)      ; RC
  add a,e
  ld e,a
  jr nc,.put
  inc d
  jr nz,.put
  inc b

.put:
  pop hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ld (hl),b
  ret

; HL = IX's entry for its cursor, for
; file (Src) or for file HL: the table
; plus 14 times it. Changes DE.

curEnt:
  rst panLd
  jr entAddr

srcEnt:
  ld hl,(Src)

entAddr:
  ld d,h
  ld e,l
  add hl,hl
  add hl,hl
  add hl,hl      ; NC: 512 files
  rst subDE      ; times 7
  add hl,hl      ; times 14
  ld e,(ix+PTAB)
  ld d,(ix+PTAB+1)
  add hl,de
  ret

; HL = the byte of IX's marks for file
; HL, A its bit. Changes B and DE.

markAt:
  ld a,l
  and 7
  ld b,a
  inc b
  ld a,$80

.bit:
  rlca
  djnz .bit
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,hl
  ld l,h
  ld h,b         ; file / 8
  ld e,(ix+PMRK)
  ld d,(ix+PMRK+1)
  add hl,de
  ret
