%include "CLASSES.INC"
%include "CONSOLE.INC"
Origin    EQU   CB_STR+1*Shift
  ORG Origin
RT_PRINT  EQU   XPrint+2*Shift
RT_CTX    EQU   XRT_CTX+2*Shift
RT_BDS    EQU   XSafe+2*Shift
BCALL     EQU   XCall+2*Shift
BkKey     EQU   XKey+2*Shift
BkPoll    EQU   XPoll+2*Shift
BkCount   EQU   XCount+2*Shift
GORAIS    EQU   XGORAIS+3*Shift

; The string functions and the string
; collector. A string value is a
; three-byte descriptor: the length,
; then the address of its bytes, which
; is zero for an empty string. Literal
; bytes stay in the program image and
; never move. A computed string's bytes
; live in string space, which grows
; down from 768 bytes below the ceiling
; (context word 16) toward the arrays.
; Context word 12 is its low end and
; word 10 the arrays' end. A string's
; bytes never change once made, so two
; descriptors may share them.

; An evaluation slot is five bytes: a
; tag, 1 for a string and 0 for a
; number, then four bytes of payload,
; a descriptor or an f32. Slots from
; the arena's base up to context word 8
; are live. The entries that take a
; slot are given its payload, and those
; that make a string write only the
; descriptor: the compiled code sets
; the tag. ST_CMP also writes its own.

; A full space is compacted to its top
; and tried once more. The collector's
; roots are the string variables, the
; live string slots and the string
; array elements. Each allocation may
; move any string's bytes, so the
; entries keep slot addresses, never
; byte addresses, across one. The
; imports are the console context and
; the transfer module's error raise.

; Record the roots and install the
; collector at context word 22, where
; DIM finds it. HL is the first string
; variable cell, DE the cells' byte
; count and BC the evaluation arena's
; base. Main registers change.

ST_INIT:
  ld (SRCELLS),hl
  ld (SRLEN),de
  ld (SREVAL),bc
  ld hl,ST_GC    ; the collector
  ld (RT_CTX+22),hl
  ret

; Join the strings in the slot payloads
; at HL and DE into the one at HL. Over
; 255 bytes is STRING TOO LONG. Main
; registers change.

ST_CAT:
  ld (SRLEFT),hl

; Keep the slots, not the bytes: the
; collector updates the descriptors.

  ld (SRRIGHT),de
  ld a,(de)      ; right length
  add a,(hl)     ; plus left length
  jp c,STLONG
  call STALLOC   ; HL = new bytes
  ld (SRNEW),hl
  ex de,hl       ; DE = destination
  ld hl,(SRLEFT)
  call STCOPY    ; left bytes
  ld hl,(SRRIGHT)
  call STCOPY    ; then right bytes
  ld hl,(SRLEFT)
  ld de,(SRRIGHT)
  ld a,(de)      ; right length
  add a,(hl)     ; joined length
  ld (hl),a
  inc hl
  ld de,(SRNEW)  ; zero when empty
  ld (hl),e      ; joined address
  inc hl
  ld (hl),d
  ret

; LEN and ASC: the string in the slot
; payload at HL becomes its length, or
; its first byte's code, as f32. ASC of
; an empty string is ILLEGAL QUANTITY.
; Main registers change.

ST_LEN:
  ld a,(hl)      ; the length
  jr ST_BYTE

ST_ASC:
  ld a,(hl)
  or a           ; empty?
  jp z,STIQ
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)      ; DE = its bytes
  dec hl
  dec hl         ; back to the slot
  ld a,(de)      ; the first one

; Store byte A as f32 at HL, as PEEK,
; INP, POS and GET's digit also use.
; A byte has at most eight significant
; bits, so the two low mantissa bytes
; are zero. Main registers change.

ST_BYTE:
  ld (hl),0      ; low mantissa bytes
  inc hl
  ld (hl),0
  inc hl
  ld c,134       ; 127 bias plus 7
  or a           ; zero?
  jr nz,STBNORM
  ld (hl),a
  inc hl
  ld (hl),a      ; f32 zero
  ret

; Shift the top set bit to bit 7, one
; less exponent each step.

STBNORM:
  bit 7,a        ; top bit reached?
  jr nz,STBTOP
  add a,a
  dec c
  jr STBNORM

STBTOP:
  and $7F        ; drop the hidden bit
  ld b,a
  ld a,c
  rrca           ; exponent bit 0
  and $80        ; goes to bit 7
  or b
  ld (hl),a      ; mantissa top byte
  inc hl
  ld a,c
  srl a          ; exponent bits 7-1
  ld (hl),a      ; and sign 0
  ret

; CHR$: the slot payload at HL holds a
; checked byte as a 16-bit integer and
; becomes the one-byte string. Main
; registers change.

ST_CHR:
  ld (SRLEFT),hl
  ld c,(hl)      ; the code
  ld b,1         ; once
  jr STGMAKE

; STRING$: HL is the count's slot
; payload and DE the character's. The
; count is a checked byte as a 16-bit
; integer. The character is one too
; when A is zero, or else a string,
; whose first byte is used. An empty
; one is ILLEGAL QUANTITY. The count's
; slot becomes the result. Main
; registers change.

ST_STG:
  ld (SRLEFT),hl
  ld b,(hl)      ; the count
  ex de,hl
  ld c,(hl)      ; a code or a length
  or a           ; a string?
  jr z,STGMAKE
  inc c
  dec c          ; empty?
  jp z,STIQ
  inc hl
  ld a,(hl)      ; its address
  inc hl
  ld h,(hl)
  ld l,a         ; its bytes
  ld c,(hl)      ; the first

; Make the string of B copies of byte C
; in the slot at SRLEFT. C is held in a
; register across the allocation, so it
; may move the string it came from.

STGMAKE:
  push bc        ; count and byte
  ld a,b         ; its length
  call STALLOC   ; HL = its place
  pop bc
  ex de,hl       ; DE = its place
  ld hl,(SRLEFT)
  ld (hl),b      ; the length
  inc hl
  ld (hl),e      ; its address
  inc hl
  ld (hl),d
  inc b
  dec b          ; no bytes?
  ret z

STGFILL:
  ld a,c         ; the byte
  ld (de),a
  inc de         ; the next place
  djnz STGFILL
  ret

; INKEY$: the next key, if any, as a
; one-byte string in the slot payload
; at DE, or "" when none is waiting. It
; does not wait. IX and IY survive the
; BDOS. Main registers change.

ST_KEY:
  ld (SRLEFT),de
  ld e,$FF       ; input, no echo
  ld c,6         ; direct console I/O
  push ix
  push iy
  call BkKey
  pop iy
  pop ix
  ld c,a         ; the key
  ld b,1         ; one byte
  or a           ; none?
  jr nz,STGMAKE
  ld b,a         ; then ""
  jr STGMAKE

; LEFT$, RIGHT$ and MID$: HL is the
; string's slot payload, DE the next
; slot's and the length is in the one
; after, each a checked byte as a
; 16-bit integer. A is 0 for LEFT$, 1
; RIGHT$, 2 MID$ with a length and 3
; MID$ without. A count past the end
; takes what there is. A MID$ start of
; 0 is ILLEGAL QUANTITY. The string's
; slot becomes the result. Main
; registers change.

ST_SUB:
  ld (SRLEFT),hl
  ld (SRRIGHT),de
  ld c,(hl)      ; its length L
  ld b,a         ; mode
  ld a,(de)      ; the n or the start
  ld l,a
  ld a,b
  cp 2           ; MID$?
  jr nc,STSMID
  ld a,l         ; LEFT$ or RIGHT$ n
  cp c           ; more than L?
  jr c,STSN
  ld a,c         ; at most L

STSN:
  ld e,a         ; the length
  ld d,0         ; LEFT$ starts at 0
  dec b          ; RIGHT$?
  jr nz,STSTAKE
  ld a,c
  sub e          ; starts at L-n
  ld d,a
  jr STSTAKE

STSMID:
  ld a,l         ; the start
  or a           ; 0 is refused
  jp z,STIQ
  dec a          ; from 1 to offset 0
  ld d,a
  ld e,255       ; all the rest
  ld a,b
  cp 3           ; no length?
  jr z,STSCLIP
  push de
  ld hl,(SRRIGHT)
  ld de,5        ; the next slot
  add hl,de
  pop de
  ld e,(hl)      ; the length wanted

STSCLIP:
  ld a,c
  sub d          ; bytes after start
  jr nc,STSROOM
  xor a          ; start past the end

STSROOM:
  cp e           ; fewer than wanted?
  jr nc,STSTAKE
  ld e,a         ; then all of those

; Take E bytes from offset D.

STSTAKE:
  ld a,d
  ld (SROFF),a   ; the offset
  ld a,e         ; the count
  call STALLOC   ; HL = their place
  ex de,hl       ; DE = destination

; The source descriptor, read again
; after the allocation.

  ld hl,(SRLEFT)
  inc hl         ; its address
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a         ; source bytes
  ld a,(SROFF)   ; the offset
  ld c,a
  ld b,0
  add hl,bc      ; from the offset
  push de        ; destination
  ld a,(SRWANT)
  ld c,a         ; count
  or a           ; nothing to take?
  jr z,STSDONE
  ldir

STSDONE:
  pop de         ; the new bytes
  ld hl,(SRLEFT)
  ld a,(SRWANT)
  ld (hl),a      ; new length
  inc hl
  ld (hl),e      ; new address
  inc hl
  ld (hl),d
  ret

STIQ:
  ld de,STIQM    ; ILLEGAL QUANTITY
  ld b,STIQN
  jp STRAISE

; STR$, INPUT and GET: make a string of
; the B bytes at HL in the slot payload
; at DE. The bytes must lie outside
; string space, where the collector
; cannot move them. Main registers
; change.

ST_MAKE:
  ld (SRLEFT),de
  ld (SRRIGHT),hl
  ld a,b         ; its length
  call STALLOC   ; HL = its place
  ex de,hl       ; DE = destination
  push de
  ld hl,(SRRIGHT)
  ld a,(SRWANT)  ; zero when empty
  ld c,a
  ld b,0         ; bytes to copy
  or a
  jr z,STMKD
  ldir

STMKD:
  pop de         ; the new bytes
  ld hl,(SRLEFT)
  ld a,(SRWANT)
  ld (hl),a      ; its length
  inc hl
  ld (hl),e      ; its address
  inc hl
  ld (hl),d
  ret

; Copy the bytes of the descriptor at HL
; to DE, leaving DE after them. A, BC
; and HL change.

STCOPY:
  ld c,(hl)      ; its length
  ld b,0
  inc hl
  ld a,(hl)      ; its address
  inc hl
  ld h,(hl)
  ld l,a         ; HL = its bytes
  ld a,c
  or a           ; nothing to copy?
  ret z
  ldir
  ret

; Compare the strings in the slot
; payloads at HL and DE with relation
; mask A: 1 greater, 2 equal, 4 less.
; The left slot becomes the f32 result,
; -1 when the relation holds and else
; 0, and is tagged a number. Bytes
; compare unsigned and a prefix is the
; lesser. Main registers change.

ST_CMP:
  ld (SRLEFT),hl
  ld (SRMASK),a
  ld b,(hl)      ; left length
  inc hl
  ld a,(hl)      ; left address
  inc hl
  ld h,(hl)
  ld l,a         ; left bytes
  ex de,hl
  ld c,(hl)      ; right length
  inc hl
  ld a,(hl)      ; right address
  inc hl
  ld h,(hl)
  ld l,a         ; right bytes
  ex de,hl

STCLOOP:
  ld a,b
  or a           ; left exhausted?
  jr z,STCLEND
  ld a,c
  or a           ; right exhausted?
  jr z,STCGT     ; left is longer
  ld a,(de)      ; right byte
  cp (hl)        ; against left byte
  jr c,STCGT     ; left byte greater
  jr nz,STCLT    ; left byte less
  inc hl         ; next left byte
  inc de
  dec b
  dec c          ; one fewer each
  jr STCLOOP

STCLEND:
  ld a,c
  or a           ; both exhausted?
  ld a,2         ; equal
  jr z,STCSET

STCLT:
  ld a,4         ; less
  jr STCSET

STCGT:
  ld a,1         ; greater

; Z after the AND means the relation
; fails. Nothing below changes flags.

STCSET:
  ld hl,SRMASK
  and (hl)       ; relation holds?
  ld hl,(SRLEFT)
  dec hl
  ld (hl),0      ; numeric tag
  inc hl
  ld (hl),0      ; f32 bytes 0 and 1
  inc hl
  ld (hl),0
  inc hl
  jr z,STCZERO
  ld (hl),$80    ; -1 is BF800000h
  inc hl
  ld (hl),$BF
  ret

STCZERO:
  ld (hl),0      ; zero
  inc hl
  ld (hl),0
  ret

%include "STRSPACE.ASM"

ModEnd:
Exports:
  DB "ZSR EQU ",0
  DW ModEnd-Origin
  DB "SR_MAKE EQU ",0
  DW ST_MAKE-Origin
  DB "SR_INIT EQU ",0
  DW ST_INIT-Origin
  DB "SR_CAT EQU ",0
  DW ST_CAT-Origin
  DB "SR_CMP EQU ",0
  DW ST_CMP-Origin
  DB "SR_SLN EQU ",0
  DW ST_LEN-Origin
  DB "SR_ASC EQU ",0
  DW ST_ASC-Origin
  DB "SR_CHR EQU ",0
  DW ST_CHR-Origin
  DB "SR_STG EQU ",0
  DW ST_STG-Origin
  DB "SR_KEY EQU ",0
  DW ST_KEY-Origin
  DB "SR_BYT EQU ",0
  DW ST_BYTE-Origin
  DB "SR_SUB EQU ",0
  DW ST_SUB-Origin
  DW $-Exports
  DB $FE
