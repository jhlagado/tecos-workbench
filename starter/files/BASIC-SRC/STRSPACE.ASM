; Return HL at A new bytes, or 0 when A
; is 0, and leave A in SRWANT. A full
; space is collected and tried again.
; Still full is OUT OF MEMORY. Every
; root descriptor stays valid, but any
; byte address into string space may be
; stale. Main registers change.

STALLOC:
  ld (SRWANT),a  ; callers read it back
  ld hl,0        ; empty needs no bytes
  or a
  ret z
  call STTRY     ; room now?
  ret nc
  call ST_GC     ; compact the space
  ld a,(SRWANT)
  call STTRY     ; room after it?
  ret nc
  ld de,STROOM   ; OUT OF MEMORY
  ld b,STROOMN
  jr STRAISE

; Take A bytes below the string low end
; if that stays at or above the arrays'
; end. Return HL at them with carry
; clear, or carry set and nothing taken.
; DE changes.

STTRY:
  ld e,a
  ld d,0         ; bytes wanted
  ld hl,(RT_CTX+12)
  or a           ; for the SBC
  sbc hl,de      ; the new low end
  ret c          ; below address 0
  ex de,hl       ; DE = new low
  ld hl,(RT_CTX+10)
  or a           ; for the SBC
  sbc hl,de      ; arrays end above?
  jr z,STTFIT    ; an exact fit
  ccf            ; carry means no room
  ret c

STTFIT:
  ex de,hl       ; HL = new low
  ld (RT_CTX+12),hl
  ret

STLONG:
  ld de,STLNG    ; STRING TOO LONG
  ld b,STLNGN

; GORAIS takes the message at DE, its
; length in B and the BASIC line in HL.

STRAISE:
  ld hl,(RT_CTX)
  jp GORAIS      ; never returns

; Compact string space to its top: move
; the live string with the highest
; address up to the free top, repoint
; every root that names it, and repeat
; until none is left below the top. The
; low end then becomes the top. A
; string named by several roots moves
; once. Main registers change.

ST_GC:
  ld hl,(6)      ; the ceiling
  ld (SRTOP),hl  ; string space's top

STGLOOP:
  ld hl,0        ; none found yet
  ld (SRBEST),hl
  ld hl,STFIND   ; search visitor
  ld (SRVISIT),hl
  call STWALK    ; find the highest
  ld hl,(SRBEST)
  ld a,h
  or l           ; any left?
  jr z,STGDONE
  ld a,(SRBLEN)
  ld c,a
  ld b,0         ; its length
  ld hl,(SRTOP)
  or a           ; for the SBC
  sbc hl,bc      ; its new address
  ld (SRTOP),hl
  ex de,hl
  ld hl,(SRBEST)
  or a           ; for the SBC
  sbc hl,de      ; already there?
  jr z,STGFIX
  add hl,de      ; HL = old address

; The move is upward and may overlap,
; so copy from the last byte down.

  add hl,bc
  dec hl         ; its last byte
  ex de,hl
  add hl,bc
  dec hl         ; destination last
  ex de,hl
  lddr           ; move it up

STGFIX:
  ld hl,STREPT   ; repoint visitor
  ld (SRVISIT),hl
  call STWALK    ; repoint descriptors
  jr STGLOOP

STGDONE:
  ld hl,(SRTOP)
  ld (RT_CTX+12),hl
  ret

; Call the routine at SRVISIT with HL at
; each root descriptor: the string
; variable cells, then each live slot
; tagged a string, then the elements of
; each string array. The visitor may
; change AF, BC, DE and HL. Main
; registers change.

STWALK:
  ld hl,(SRCELLS)
  ld de,(SRLEN)

STWCELL:
  ld a,d
  or e           ; cells left?
  jr z,STWSLOT
  call STVISIT
  inc hl
  inc hl
  inc hl         ; next cell
  dec de
  dec de
  dec de         ; three fewer bytes
  jr STWCELL

STWSLOT:
  ld hl,(SREVAL)

; Slots below the frontier at context
; word 8 are live.

STWSLP:
  ex de,hl
  ld hl,(RT_CTX+8)
  or a           ; for the SBC
  sbc hl,de      ; below the frontier?
  ex de,hl
  jr z,STWARR
  jr c,STWARR
  ld a,(hl)      ; slot tag
  inc hl         ; its payload
  dec a          ; a string?
  call z,STVISIT
  ld de,4
  add hl,de      ; next slot
  jr STWSLP

; Array blocks lie from context word 20,
; zero when there are none, to word 10.
; A block is the subscript count, the
; element size, a size word for each
; subscript, then the elements.

STWARR:
  ld hl,(RT_CTX+20)
  ld a,h
  or l           ; any arrays?
  ret z

STWBLK:
  ex de,hl
  ld hl,(RT_CTX+10)
  or a           ; for the SBC
  sbc hl,de      ; blocks left?
  ex de,hl
  ret z
  ld b,(hl)      ; subscript count
  inc hl
  ld c,(hl)      ; element size
  inc hl
  ld de,1        ; element count

; DE = the product of the size words.

STWDIM:
  push bc
  ld a,(hl)      ; size word
  inc hl
  push hl
  ld h,(hl)
  ld l,a
  call STMUL     ; size * count
  ex de,hl       ; DE = count
  pop hl
  inc hl         ; next size word
  pop bc
  djnz STWDIM
  ld a,c
  cp 3           ; string elements?
  jr nz,STWSKIP

STWELEM:
  ld a,d
  or e           ; elements left?
  jr z,STWBLK
  call STVISIT
  inc hl
  inc hl
  inc hl         ; next element
  dec de
  jr STWELEM

STWSKIP:
  push hl        ; the elements
  ex de,hl       ; HL = count
  ld e,c
  ld d,0         ; element size
  call STMUL     ; their bytes
  pop de         ; the elements
  add hl,de      ; past the elements
  jr STWBLK

; Call the visitor with HL, keeping HL,
; DE and BC for the walk.

STVISIT:
  push hl        ; walker state
  push de
  push bc
  call STCALL    ; the visit
  pop bc
  pop de
  pop hl         ; walker state back
  ret

; Swap the visitor's address in for HL
; on the stack and return into it.

STCALL:
  push hl        ; descriptor
  ld hl,(SRVISIT)
  ex (sp),hl     ; HL back, routine
  ret            ; enter it

; HL = HL * DE, low 16 bits. DIM
; checked the products for overflow
; when it made the block. A, BC and DE
; change.

STMUL:
  ld b,h
  ld c,l         ; multiplicand
  ld hl,0        ; product
  ld a,16        ; multiplier bits

STMLOOP:
  add hl,hl      ; product doubles
  ex de,hl
  add hl,hl      ; top multiplier bit
  ex de,hl
  jr nc,STMSKIP
  add hl,bc      ; add multiplicand

STMSKIP:
  dec a
  jr nz,STMLOOP
  ret

; Visitor: keep the descriptor at HL in
; SRBEST and SRBLEN if its bytes lie in
; string space, below the free top and
; at or above the best so far. Empty
; strings and literals are passed over.

STFIND:
  ld a,(hl)      ; length
  or a           ; empty is skipped
  ret z
  ld c,a         ; kept for SRBLEN
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)      ; its address
  ld hl,(RT_CTX+12)
  ex de,hl
  or a           ; for the SBC
  sbc hl,de      ; in string space?
  ret c
  add hl,de      ; HL = address
  ex de,hl
  ld hl,(SRTOP)
  scf            ; strictly below
  sbc hl,de      ; the free top?
  ret c
  ld hl,(SRBEST)
  scf            ; not below the best
  sbc hl,de      ; found so far?
  ret nc
  ld (SRBEST),de
  ld a,c         ; and its length
  ld (SRBLEN),a
  ret

; Visitor: repoint the descriptor at HL
; to SRTOP if it names the string just
; moved, from SRBEST.

STREPT:
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)      ; its address
  push hl
  ld hl,(SRBEST)
  or a           ; for the SBC
  sbc hl,de      ; the moved string?
  pop hl
  ret nz
  ld de,(SRTOP)  ; where it went
  ld (hl),d      ; its new address
  dec hl
  ld (hl),e
  ret

STROOM:   DB    "?OUT OF MEMORY"
          DB    " ERROR IN "
STROOMN   EQU   $-STROOM
STIQM:    DB    "?ILLEGAL QUANTITY"
          DB    " ERROR IN "
STIQN     EQU   $-STIQM
STLNG:    DB    "?STRING TOO LONG"
          DB    " ERROR IN "
STLNGN    EQU   $-STLNG

; The roots ST_INIT records, and the
; working state of one call.

SRCELLS:  DW    0
SRLEN:    DW    0
SREVAL:   DW    0
SRLEFT:   DW    0
SRRIGHT:  DW    0
SRNEW:    DW    0
SRTOP:    DW    0
SRBEST:   DW    0
SRVISIT:  DW    0
SRMASK:   DB    0
SRWANT:   DB    0
SRBLEN:   DB    0
SROFF:    DB    0
