; The terminal's row edits: characters
; and lines inserted, deleted and
; cleared, and the cursor's drawing.

; HL=LINEBUF+A. Caller bounds A first.
; Keeps A/BC/DE. Changes F.

LBADR:
  push de
  ld e,a
  ld d,0
  ld hl,LINEBUF
  add hl,de
  pop de
  ret

; CSI n @: insert blanks at the cursor,
; shift retained cells right, lose those
; past the edge. VTNC supplies positive
; B and remaining C. Z bypasses row I/O.
; Skip a zero transfer before LDDR.
; VTBLNK fills B cells and writes back.
; Cursor coordinates stay.
; Changes AF/BC/DE/HL and driver regs.

VTICH:
  call VTNC
  ret z
  push bc
  ld a,c
  sub b
  jr z,VTICF     ; none: only blanks to
                 ; write
  push af
  ld a,(VWID)
  dec a
  call LBADR
  ex de,hl
  ld a,(VWID)
  dec a
  sub b
  call LBADR
  pop af

; Copy from the right to preserve cells
; whose source and destination overlap.

  ld c,a
  ld b,0
  lddr

VTICF:
  pop bc
  ld a,(VCOL)

VTBLNK:
  call LBADR     ; B blanks from LINEBUF
                 ; + A

VTBLL:
  ld (hl),' '    ; a blank in each cell
  inc hl
  djnz VTBLL
  ld a,(VROW)
  ld b,a
  jp VWRROW

; CSI n P: delete cells at the cursor,
; shift later cells left and blank the
; last B through VTBLNK. VTNC supplies
; positive B. Z bypasses row I/O. Skip
; a zero transfer before LDIR. Cursor
; coordinates stay. Changes AF/BC/DE/HL
; and driver registers.

VTDCH:
  call VTNC
  ret z
  push bc
  ld a,c
  sub b
  jr z,VTDCF     ; none: only blanks to
                 ; write
  push af
  ld a,(VCOL)
  call LBADR
  ex de,hl
  ld a,(VCOL)
  add a,b
  call LBADR
  pop af
  ld c,a
  ld b,0
  ldir

VTDCF:
  pop bc
  ld a,(VWID)    ; the last B cells
                 ; blanked
  sub b
  jr VTBLNK

; Line edit count: Z outside the scroll
; region, no row/column edit and B/C/E
; not results. Inside: NZ, C=cursor row,
; E=rows through VSBOT, B=count clipped
; to E (>=1), VCOL=0.
; Changes AF/E/HL plus B/C results.

VTNR:
  ld a,(VROW)
  ld hl,VSTOP
  cp (hl)
  jr c,VTNRNO
  ld c,a
  ld a,(VSBOT)
  sub c
  jr c,VTNRNO
  inc a
  ld e,a
  call VTN
  ld a,b
  cp e
  jr c,VTNR1
  ld b,e

VTNR1:
  xor a
  ld (VCOL),a
  inc a
  ret

VTNRNO:
  xor a
  ret

; CSI n L/M: insert/delete lines only
; when VTNR returns NZ. Outside region
; no row/column edit. Inside, column 0
; and cursor row stays.
; Changes AF/BC/DE/HL and driver regs.

VTDL:
  call VTNR
  ret z
  jr VTDLR

; CSI L: as CSI M above, into VTILR.

VTIL:
  call VTNR
  ret z

; Insert B>=1 blank rows at C, with
; C+B<=VSBOT+1. Begin the row move then
; copy D-B to D from bottom up via
; LINEBUF, preserving overlap. VTCLRN
; blanks the first B rows from C. VDP
; reads shown and writes hidden page.
; Changes AF/BC/DE/HL and driver regs.

VTILR:
  push bc
  call VTMBEG
  pop bc
  ld a,(VSBOT)
  ld d,a

VTILL:
  ld a,c
  add a,b
  ld e,a
  ld a,d
  cp e
  jr c,VTCLRN
  push bc
  push de
  sub b          ; row D-B is copied to
                 ; row D
  ld b,a
  call VRDROW    ; row D-B into LINEBUF
  pop de
  push de        ; D back for the write
  ld b,d
  call VWRROW    ; LINEBUF to row D
  pop de         ; the loop's rows and
                 ; count back
  pop bc
  dec d          ; the next row up
  jr VTILL

; Delete B>=1 rows at C, with
; C+B<=VSBOT+1. Begin the row move then
; copy D+B to D from top down via
; LINEBUF, preserving overlap. VTCLRN
; blanks the final B rows. Cursor row
; stays. VTLF uses this for scrolling.
; Changes AF/BC/DE/HL and driver regs.

VTDLR:
  push bc
  call VTMBEG
  pop bc
  ld d,c

VTDLL:
  ld a,(VSBOT)
  inc a          ; VSBOT+1 less the
                 ; count
  sub b
  ld e,a         ; E = VSBOT+1-B, the
                 ; first row blanked
  ld a,d
  cp e
  jr nc,VTDLC
  ld c,d         ; the row, kept with
  push bc        ; the count: E is
                 ; worked out again
  add a,b        ; row D+B is copied to
                 ; row D
  ld b,a
  call VRDROW    ; row D+B into LINEBUF
  pop bc
  push bc        ; C back for the write
  ld b,c
  call VWRROW    ; LINEBUF to row D
  pop bc         ; the count and row
  ld d,c
  inc d          ; the next row down
  jr VTDLL

VTDLC:
  ld c,d         ; the B rows from E are
                 ; blanked

; Clear B>=1 rows from C within the
; active geometry, saving BC across each
; clear. Tail-call VTMEND to end the
; move without showing the VDP page.
; Console input calls VTFLIP separately.
; Changes AF/BC/DE/HL and driver regs.

VTCLRN:
  push bc
  ld b,c
  ld c,0
  call VCLREOL
  pop bc
  inc c          ; the next row
  djnz VTCLRN    ; B rows in all
  jr VTMEND

; A=min(A,(HL)-1), positive dimension.
; Keeps HL/BC/DE. Changes F.

VTCLIP:
  cp (hl)
  ret c
  ld a,(hl)
  dec a
  ret

; A=1, NZ only for VCLAIM!=0 and current
; CRT. Else A=0, Z. UC1 is unaffected
; by a VDP claim. No owner identity.
; Keeps BC/DE/HL. Changes F.

VTOWN:
  ld a,(VCLAIM)
  or a
  ret z
  ld a,(CONMOD)
  xor CMCRT
  jr z,VTOWN1
  xor a
  ret

VTOWN1:
  inc a
  ret

; Show/hide the cursor by inverting its
; cell. Claimed current VDP: no action.
; VCURV prevents repeated inversion.
; VCURV can update at pending wrap
; without accessing a cell. Keeps BC.
; Changes AF/HL and driver clobbers,
; including DE in supplied drivers.

CURSHOW:
  call VTOWN
  ret nz
  ld hl,VCURV
  ld a,(hl)
  or a
  ret nz
  inc (hl)
  jr CURFLIP

CURHIDE:
  call VTOWN
  ret nz
  ld hl,VCURV
  ld a,(hl)
  or a
  ret z
  ld (hl),0

CURFLIP:
  ld a,(VCOL)    ; no cursor cell while
                 ; a wrap is pending
  ld hl,VWID
  cp (hl)
  ret nc
  push bc
  ld hl,(VROW)   ; L = row, H = column
  ld b,l
  ld c,h
  push bc
  call VGET
  pop bc         ; position over VGET
  xor $80        ; toggle reverse bit
  call VPUT
  pop bc
  ret
