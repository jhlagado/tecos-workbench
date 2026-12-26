FNDONE:
  ld (CT_NEXT),hl
  inc hl         ; the link at +1
  ld e,(hl)      ; DE = the frame below
  inc hl
  ld d,(hl)
  ld (CTHEAD),de
  ret            ; on after the NEXT

FNNONE:
  ld hl,(RT_CTX)
  ld de,FORNWF   ; NEXT WITHOUT FOR
  ld b,FORNWFN
  jp GORAIS      ; never returns

; Compare a copy of FORVAR's f32 value
; with the limit in the frame at
; FORFRM, using F32CMP's relation mask
; A. Return NZ when the relation holds.
; Main registers change.

FNCMP:
  push af        ; the mask
  ld hl,(FORVAR)
  ld de,FORCTMP
  ld bc,4        ; one f32 value
  ldir           ; F32CMP writes here
  ld hl,(FORFRM)
  ld de,9        ; to +9
  add hl,de      ; the limit
  ex de,hl
  ld hl,FORCTMP
  pop af
  call F32CMP    ; -1 or 0 in the copy
  ld a,(FORCTMP+3)
  or a           ; -1 has a nonzero top
  ret

; Find, among the FOR frames above the
; newest GOSUB, the newest one for the
; cell in FORVAR, or the newest of all
; when FORVAR is zero. Return HL at it
; and carry clear, or carry set when
; there is none. Main registers change.

FFIND:
  ld hl,(CTHEAD)

FFLOOP:
  ld a,h
  or l           ; no more frames?
  scf            ; none found
  ret z
  ld a,(hl)
  or 1           ; a FOR frame, tag 2
  cp 3           ; or 3?
  scf            ; else a GOSUB: none
  ret nz
  ld de,(FORVAR)
  ld a,d
  or e           ; any variable?
  ret z          ; carry clear from OR
  push hl        ; the frame
  inc hl
  inc hl
  inc hl         ; the variable field
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a         ; HL = its cell
  or a           ; clear borrow
  sbc hl,de      ; the same variable?
  pop hl
  ret z          ; found, carry clear
  inc hl
  ld e,(hl)      ; DE = the frame below
  inc hl
  ld d,(hl)
  ex de,hl
  jr FFLOOP

FORONE:   DB    $00,$00,$80,$3F
FORWONE:  DB    1,0,0,0
FOROOM:   DB    "?OUT OF MEMORY ERROR"
          DB    " IN "
FOROOMN   EQU   $-FOROOM
FORNWF:   DB    "?NEXT WITHOUT FOR"
          DB    " ERROR IN "
FORNWFN   EQU   $-FORNWF
FORVAR:   DW    0
FORSTEP:  DW    0
FORBODY:  DW    0
FORFRM:   DW    0
FORTAG:   DB    0
FORLW:    DB    0
FORSH:    DW    0
FORIL:    DW    0
FORIS:    DW    0
FORWRD:   DW    0
FORBIG:   DB    $00,$00,$80,$47
FORLTMP:  DS    4
FORCTMP:  DS    4
