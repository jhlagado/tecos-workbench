; Video terminal, VWID by VHGT. Serial
; output bypasses this interpreter.
; Require positive geometry, width <=80,
; valid vectors/state and classic bank.
; Use the caller stack, with no console
; interrupt re-entry. The public console
; boundary handles claims, not every
; helper. Driver clobbers apply.
; VPUT: A at row B, column C.
; VGET: A from that cell. VCLREOL clears
; from it. VRDROW/VWRROW transfer row B
; via LINEBUF.

; Input 20h-7Eh prints. DEL and 80h-FFh
; are ignored. High-bit stored glyphs
; encode reverse video and the cursor.
; Wrap occurs only at the next printable
; after the final column. The input wait
; shows the cursor, output hides it.
; CR, LF, BS, HT (8-column), FF and ESC:
;   CSI n A/B/C/D: move cursor
;   CSI r;c H/f: screen position
;   CSI J/2J, K: erase
;   CSI 0/7 m: normal/reverse
;   CSI n @/P: insert/delete characters
;   CSI t;b r: scroll region
;   CSI n L/M: insert/delete lines
; Other finals are consumed and ignored.

; Output byte C, hiding any drawn cursor
; first. ESCST routes an active sequence
; to VTESC. Otherwise controls go to
; VTCTL and printable ASCII uses VATTR.
; Pending wrap sets VCOL=0 and calls
; VTLF before drawing. Column may then
; equal VWID again.
; Changes AF/BC/DE/HL and driver regs.

VTOUT:
  call CURHIDE
  ld a,(ESCST)
  or a
  jp nz,VTESC
  ld a,c
  cp $20
  jr c,VTCTL
  cp $7F
  ret nc
  ld hl,VATTR
  or (hl)
  ld e,a
  ld a,(VCOL)
  ld hl,VWID
  cp (hl)
  jr c,VTNOWR
  xor a
  ld (VCOL),a
  push de        ; glyph over scroll
  call VTLF
  pop de

; The first cell after a clear takes
; the shell's message off row 0. Kept
; in line, as it runs for every cell.

VTNOWR:
  ld hl,SHVIS
  bit 7,(hl)
  ld (hl),1      ; cells to read
  call nz,VTMSG
  ld a,e
  ld hl,(VROW)
  ld b,l
  ld c,h
  call VPUT
  ld a,(VCOL)
  inc a

VTCOL:
  ld (VCOL),a
  ret

; Clear row 0, the shell's message.
; Keeps DE and the cursor. Changes
; AF/BC/HL and driver registers.

VTMSG:
  push de
  ld bc,0
  call VCLREOL
  pop de
  ret

; Control byte A=C: CR sets column 0, LF
; moves down without changing column.
; BS moves left, from column 0 to the
; last column of the row above, and
; from pending wrap to the last column.
; HT reaches the next 8-column stop or
; last column. FF clears and homes but
; keeps region/attributes. ESC starts
; state 1. Other controls do nothing.
; Changes AF/BC/DE/HL and callee regs.

VTCTL:
  cp 13
  jr z,VTCR
  cp 10
  jr z,VTLF
  cp 8
  jr z,VTBS
  cp 9
  jr z,VTTAB
  cp 12
  jr z,VTFF
  cp 27
  ret nz
  ld a,1
  ld (ESCST),a
  ret

VTCR:
  xor a
  jr VTCOL

VTBS:
  ld a,(VCOL)
  ld hl,VWID     ; from a pending wrap,
                 ; back to the last
                 ; column
  cp (hl)
  jr c,VTBS1     ; before the edge: as
                 ; it is
  ld a,(hl)      ; past it: from column
                 ; VWID

VTBS1:
  or a
  jr nz,VTBS2
  ld hl,VROW     ; column 0: the end of
  or (hl)        ; the row above, if any
  ret z
  dec (hl)
  ld a,(VWID)

VTBS2:
  dec a
  jr VTCOL

VTTAB:
  ld a,(VCOL)
  or 7
  inc a
  ld hl,VWID
  cp (hl)
  jr c,VTCOL
  ld a,(hl)
  dec a
  jr VTCOL

VTFF:
  call VTCLS

; Home the cursor: VROW and VCOL to 0.
; FF, CSI r and the VDP release enter
; here. Changes HL.

VTHOME:
  ld hl,0        ; VROW and VCOL
  ld (VROW),hl
  ret

; Line feed: at VSBOT delete one row at
; VSTOP. Otherwise advance if below the
; screen's last row. Column stays.
; Scrolling keeps the logical cursor row
; and tail-calls VTDLR with B=1.
; Changes AF/HL, also BC/DE and driver
; registers when scrolling.

VTLF:
  ld a,(VROW)
  ld hl,VSBOT
  cp (hl)
  jr z,VTLFS
  inc a
  ld hl,VHGT
  cp (hl)
  ret nc
  ld (VROW),a
  ret

VTLFS:
  dec hl         ; VSTOP is below VSBOT
  ld c,(hl)
  ld b,1         ; B = 1: one line
  jp VTDLR

; Set region to 0..VHGT-1, VHGT>0.
; Cursor, attributes and parser stay.
; Changes AF.

VTREGR:
  xor a
  ld (VSTOP),a
  ld a,(VHGT)
  dec a
  ld (VSBOT),a
  ret

; Escape parser: A=ESCST, C=input byte.
; State 1: '[' starts parameters. Any
; other byte is consumed and ends it.
; '[' sets ESCP1=0, ESCP2=FFh (absent),
; state 2. State 3 collects the second.
; Digits accumulate modulo 256. Each ';'
; resets the second parameter to zero.
; '?' and intermediates below 40h leave
; the state active. A final >=40h clears
; ESCST before dispatch. Second value
; 255 also means absent. No full ANSI
; grammar. Changes AF/BC/DE/HL.

VTESC:
  dec a          ; state 1?
  jr nz,VTPAR
  ld a,c
  cp '['
  ld a,0
  jr nz,VTESCX
  ld hl,$FF00    ; P1=0, P2 absent
  ld (ESCP1),hl
  ld a,2

VTESCX:
  ld (ESCST),a
  ret

VTPAR:
  ld a,c
  cp '0'
  jr c,VTPNOD
  cp '9'+1
  jr nc,VTPNOD
  sub '0'
  ld b,a
  ld hl,ESCP1
  ld a,(ESCST)
  cp 2
  jr z,VTPD
  inc hl

VTPD:
  ld a,(hl)
  add a,a
  ld e,a
  add a,a
  add a,a
  add a,e
  add a,b        ; modulo 256: a large
                 ; value wraps
  ld (hl),a
  ret

VTPNOD:
  cp ';'
  jr nz,VTPFIN
  xor a
  ld (ESCP2),a
  ld a,3         ; state 3
  jr VTESCX

VTPFIN:
  cp $40
  ret c          ; below 40h, '?' too:
                 ; keep collecting
  xor a          ; a final byte: the
                 ; sequence ends
  ld (ESCST),a
  ld a,c
  ld hl,VTFTAB
  ld b,VTFCNT

VTFLP:
  cp (hl)        ; final byte?
  inc hl
  jr z,VTFHIT
  inc hl
  inc hl
  djnz VTFLP
  ret            ; unknown: ignored

VTFHIT:
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  jp (hl)

; CSI t;b r: 1-based scroll region.
; First 0 means top 0. Second FFh/0 is
; VHGT-1. Ignore bottom>=VHGT or <=top
; without changing region/cursor. Else
; commit at least two rows and home to
; screen row/column 0. Changes AF/C/HL.
; B and DE stay.

VTREG:
  ld a,(ESCP1)
  or a
  jr z,VTREG1
  dec a

VTREG1:
  ld c,a
  ld a,(ESCP2)
  inc a          ; FFh (absent) and 0
                 ; both mean the last
                 ; row
  jr z,VTREGB    ; FFh: no second
                 ; parameter
  dec a
  jr z,VTREGB    ; 0: the default too
  dec a          ; b-1, the 0-based
                 ; bottom
  jr VTREGC

VTREGB:
  ld a,(VHGT)
  dec a

VTREGC:
  ld hl,VHGT
  cp (hl)        ; the bottom off the
                 ; screen: ignored
  ret nc
  cp c           ; bottom at or above
                 ; top: ignored
  ret c
  ret z
  ld h,a         ; VSBOT follows VSTOP
  ld l,c
  ld (VSTOP),hl
  jp VTHOME

; B=ESCP1, absent/zero changed to 1.
; Other byte values stay, including 255.
; Changes AF. Other registers stay.

VTN:
  ld a,(ESCP1)
  or a
  jr nz,VTN1
  inc a

VTN1:
  ld b,a
  ret

; Final actions enter with ESCST=0 and
; ESCP1/ESCP2 set, and return by RET.
; They may change AF/BC/DE/HL. Cursor
; moves clip to screen, not the region.
; CSI n A: subtract VTN count from row,
; saturating at 0. VTSETR stores row.

VTUP:
  call VTN
  ld a,(VROW)
  sub b
  jr nc,VTSETR
  xor a

VTSETR:
  ld (VROW),a
  ret

; CSI n B: add count to row, saturate
; byte overflow before clipping to
; VHGT-1. Column and region stay.
; Changes AF/B/HL.

VTDOWN:
  call VTN
  ld a,(VROW)
  add a,b
  jr nc,VTDN1
  sbc a,a        ; carry: FFh
                 ; clipping to the
                 ; dimension

VTDN1:
  ld hl,VHGT
  call VTCLIP
  jr VTSETR

; CSI n C: add count to column, saturate
; byte overflow before clipping to
; VWID-1. Row and region stay. VTSETC
; also serves left and position actions.
; Changes AF/B/HL.

VTRIGHT:
  call VTN
  ld a,(VCOL)
  add a,b
  jr nc,VTRT1    ; past 255: saturate as
                 ; above
  sbc a,a        ; carry: FFh

VTRT1:
  ld hl,VWID
  call VTCLIP

VTSETC:
  ld (VCOL),a
  ret

; CSI n D: subtract count from column,
; saturating at 0. Row and region stay.
; Changes AF/B.

VTLEFT:
  call VTN
  ld a,(VCOL)
  sub b
  jr nc,VTSETC
  xor a
  jr VTSETC

; CSI r;c H/f: 1-based screen position,
; clipped to VHGT/VWID. First 0 means
; row 0. Second FFh/0 means column 0.
; Coordinates are not region-relative.
; Changes AF/HL.

VTPOS:
  ld a,(ESCP1)
  or a
  jr z,VTPR
  dec a

VTPR:
  ld hl,VHGT
  call VTCLIP
  ld (VROW),a
  ld a,(ESCP2)   ; the column the same
                 ; way
  inc a          ; FFh (absent) and 0
                 ; both mean column 1
  jr z,VTPC      ; FFh: no second
                 ; parameter
  dec a
  jr z,VTPC      ; 0: column 0 too
  dec a          ; c-1, the 0-based
                 ; column

VTPC:
  ld hl,VWID
  call VTCLIP
  jr VTSETC

; CSI 2J clears all. Any other first
; parameter clears from the cursor cell
; to screen end. Cursor coordinates
; stay, including pending wrap.
; Changes AF/BC/DE/HL and driver regs.

VTED:
  ld a,(ESCP1)
  cp 2
  jr z,VTCLS
  ld hl,(VROW)
  ld b,l
  ld c,h
  jr VTEDL

; Clear all rows through VCLREOL from
; column 0. Cursor and region stay.
; Caller supplies valid positive video
; geometry/vectors and handles claims.
; Changes AF/BC and driver clobbers,
; including DE/HL in supplied drivers.

VTCLS:
  xor a
  ld (SHVIS),a   ; nothing to read
  ld bc,0

VTEDL:
  push bc
  call VCLREOL
  pop bc
  ld c,0
  inc b
  ld a,(VHGT)
  cp b
  jr nz,VTEDL
  ret

; CSI K ignores parameters: clear from
; the cursor cell to the row's end.
; Cursor and region stay. Driver/action
; register clobbers apply.

VTEL:
  ld hl,(VROW)
  ld b,l
  ld c,h
  jp VCLREOL

; CSI m: apply ESCP1 then ESCP2, later
; recognised value winning. 0=normal,
; 7=reverse. FFh and other values leave
; VATTR unchanged.

VTSGR:
  ld a,(ESCP1)
  call VTSGR1
  ld a,(ESCP2)

; Attribute A: 0 normal, 7 reverse.
; FFh/others leave VATTR unchanged.
; Changes AF. Other registers stay.

VTSGR1:
  or a
  jr z,VTSGRS    ; 0: normal
  cp 7
  ret nz
  ld a,$80       ; 7: reverse

VTSGRS:
  ld (VATTR),a
  ret

; Character edits use LINEBUF, then
; write the complete row back. VTNC:
; Z at/past width, B/C not results, DE
; kept. Else NZ, C=cells remaining and
; B=count clipped to C, at least 1, with
; the cursor row read into LINEBUF
; through VRDROW, which may change DE
; and driver registers. Changes AF/HL
; plus B/C results.

VTNC:
  ld a,(VWID)
  ld hl,VCOL
  sub (hl)       ; cells from the cursor
                 ; to the edge
  jr z,VTNCZ     ; none: the cursor at
                 ; the edge
  jr c,VTNCZ     ; or past it, waiting
                 ; to wrap
  ld c,a
  call VTN
  ld a,b
  cp c
  jr c,VTNC1
  ld b,c

VTNC1:
  push bc
  ld a,(VROW)
  ld b,a
  call VRDROW    ; row to LINEBUF
  pop bc
  or 1           ; NZ for the caller
  ret

VTNCZ:
  xor a          ; Z: nothing to edit
  ret
