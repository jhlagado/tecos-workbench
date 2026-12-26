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