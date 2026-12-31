; BDOS allocation vectors: marking each
; file's blocks, the bit operations and
; the drive masks with their checks.

; Raise the current drive's saved DPH+6
; mark to DIRUSED only when lower. A
; BIOS write may already have raised it.
; Input DPHPTR identifies the DPH.
; Changes AF/BC/DE/HL.

DUSAVE:
  call DUPTR     ; HL=DPH+6 mark
  ld de,(DIRUSED)
  ld c,(hl)      ; saved mark low
  inc hl
  ld b,(hl)
  push hl        ; save high-byte
                 ; address
  ld h,b
  ld l,c
  or a
  sbc hl,de      ; saved mark vs DIRUSED
  pop hl
  ret nc         ; NC: saved mark >= it
  ld (hl),d      ; publish larger mark
  dec hl
  ld (hl),e
  ret

; Sum floor(DSM/8)+1 allocation-vector
; bytes from ALVLEN, modulo 65536
; through SUMDE. Return DE=sum, HL at
; DPH+2 and BC=0. Changes AF. Equal
; sums do not prove identical bytes.

ALVSUM:
  call ALVLEN    ; vector bytes at HL
  ex de,hl       ; SUMDE source in DE
  ld hl,0        ; 16-bit sum from zero
  call SUMDE     ; allocation bytes
  ex de,hl       ; DE=sum
  ld hl,(DPHPTR)
  inc hl
  inc hl         ; saved checksum
  ret

; Return HL=(DPHPTR)+6, the current
; drive's directory-mark word. Changes
; BC/F.

DUPTR:
  ld hl,(DPHPTR)
  ld bc,6        ; DPH directory mark
  add hl,bc
  ret

; Return BC=floor(DSM/8)+1 from DPB
; bytes 5/6 and HL=(ALVPTR), the BIOS
; allocation vector. Preserve
; A/DE/IX/IY. Changes BC/HL/F.

ALVLEN:

  ld hl,(DPBPTR)
  ld bc,5        ; DPB+5: DSM word
  add hl,bc
  ld c,(hl)
  inc hl
  ld b,(hl)
  srl b          ; three shifts: /8
  rr c
  srl b
  rr c
  srl b
  rr c
  inc bc         ; include final byte

  ld hl,(ALVPTR)
  ret

; Clear the current allocation vector
; using ALVLEN's base/count. Reserve
; directory blocks by copying DPB
; AL0/AL1 (bytes 9/10) to its first two
; bytes. The supported vector must hold
; both bytes. Changes AF/BC/DE/HL.

INITALV:
  call ALVLEN    ; vector length/base

CLRAVL:
  ld (hl),0
  inc hl
  dec bc         ; DEC BC keeps flags
  ld a,b         ; explicit count test
  or c
  jr nz,CLRAVL

  ld hl,(DPBPTR)
  ld bc,9        ; DPB+9: AL0/AL1
  add hl,bc

  ld de,(ALVPTR)
  ld a,(hl)      ; reserved blocks 0..7
  ld (de),a
  inc hl
  inc de
  ld a,(hl)      ; reserved blocks 8..15
  ld (de),a
  ret

; Process the four 32-byte entries at
; (DIRPTR) through PARENT. Set ENTPTR to
; the record base and ENTLEFT=4. Uses
; that shared scratch. Changes
; AF/BC/DE/HL/IX.

PARDIR:

  ld hl,(DIRPTR)
  ld (ENTPTR),hl
  ld a,4         ; four slots/record
  ld (ENTLEFT),a

PARELOOP:
  call PARENT    ; count/mark next entry
  ld hl,ENTLEFT
  dec (hl)       ; entries left
  jr nz,PARELOOP
  ret

; Process the entry at (ENTPTR), advance
; ENTPTR and increment DIRCNT. If the
; user byte is E5h, skip allocation
; work. Otherwise set DIRUSED to that
; one-past count and mark blocks from
; byte 16.
; DSM<256 uses 16 byte cells. Otherwise
; use eight little-endian words. ALLEFT
; counts cells. Save traversal HL around
; MARKBLK, which skips zero/past-DSM
; references. IX remains the DPB for
; width tests, even after a zero cell.
; Changes AF/BC/DE/HL/IX.

PARENT:

  ld hl,(ENTPTR)
  push hl        ; keep current entry
  ld de,32       ; 32-byte stride
  add hl,de
  ld (ENTPTR),hl
  pop hl

  ld de,(DIRCNT)
  inc de
  ld (DIRCNT),de
  ld a,(hl)
  cp $E5         ; E5h: empty only
  ret z

  ld (DIRUSED),de
  call ENTCNT    ; ALLEFT cells, IX=DPB

PARCELL:
  call ENTCELL   ; DE=next block
  push hl        ; save map pointer
  call MARKBLK   ; skip zero/past DSM
  ld hl,ALLEFT
  dec (hl)       ; cells left
  pop hl
  jr nz,PARCELL
  ret

; Free blocks from the deleted entry at
; (MATCHPTR), after its caller has
; successfully written the deletion.
; Walk byte 16's map: 16 byte cells for
; DSM<256 or eight little-endian words
; otherwise.
; CLRBLK skips zero/past-DSM cells. Save
; traversal HL around it. ALLEFT counts
; cells and IX remains the DPB for width
; tests. Changes AF/BC/DE/HL/IX.

FREEENT:

  ld hl,(MATCHPTR)
  call ENTCNT    ; ALLEFT cells, IX=DPB

FREECELL:
  call ENTCELL   ; DE=next block
  push hl        ; save map pointer
  call CLRBLK    ; skip zero/past DSM
  ld hl,ALLEFT
  dec (hl)       ; cells left
  pop hl
  jr nz,FREECELL
  ret

; HL=a directory entry. Step HL to its
; block map at byte 16, set IX=DPB and
; ALLEFT to the cell count: 16 bytes
; for DSM<256, else eight words.
; Changes AF/DE.

ENTCNT:
  ld de,16       ; map offset 16
  add hl,de
  ld ix,(DPBPTR)
  ld a,(ix+6)    ; DSM high byte
  or a           ; Z: byte cells
  ld a,16
  jr z,ENTCN1
  ld a,8         ; eight word cells

ENTCN1:
  ld (ALLEFT),a  ; cell count
  ret

; DE=the block number in the map cell
; at HL, HL stepped past it. IX=DPB.
; Changes AF.

ENTCELL:
  ld e,(hl)      ; block low byte
  ld d,0
  inc hl
  ld a,(ix+6)    ; DSM high byte
  or a
  ret z          ; byte cells: no high
  ld d,(hl)      ; word high byte
  inc hl
  ret

; Mark block DE allocated. BITPTR skips
; 0/past-DSM references. Otherwise OR
; its mask into the vector byte. Changes
; AF/BC/DE/HL. IX may become the DPB.

MARKBLK:
  call BITPTR    ; HL=byte, A=mask
  ret z          ; Z: no vector bit
  or (hl)
  ld (hl),a
  ret

; Free block DE's allocation bit. BITPTR
; skips 0/past-DSM references. Otherwise
; AND the vector byte with the
; complemented mask, keeping other bits.
; Changes AF/BC/DE/HL. IX may become the
; DPB.

CLRBLK:
  call BITPTR    ; HL=byte, A=mask
  ret z          ; Z: no vector bit
  cpl            ; keep every other bit
  and (hl)
  ld (hl),a
  ret

; Locate block DE's MSB-first vector
; bit. For DE=0 return Z without loading
; IX. For DE>DSM return Z after BLKPAST
; sets IX. Marking/freeing tolerate
; these cells. A zero block reads as
; EOF. A nonzero past-DSM read instead
; takes CHKBLK's error.
; Otherwise return NZ,
; HL=(ALVPTR)+floor(DE/8) and
; A=80h>>(DE&7). BC/DE change. A/HL/F
; are results. IX is the DPB for nonzero
; input.

BITPTR:
  ld a,d
  or e
  ret z          ; 0: unallocated cell
  call BLKPAST   ; carry: past DSM
  sbc a,a        ; carry -> FFh
  inc a          ; FFh -> 0/Z
  ret z
  ld a,e
  and 7          ; bit position 0..7
  ld b,a
  ex de,hl       ; block index -> HL
  call SRLHL2
  call SRLHL     ; block/8

  ld de,(ALVPTR)
  add hl,de
  inc b          ; 1..8 rotates
  ld a,1         ; the first gives 80h

SHIFBIT:
  rrca           ; MSB-first mask
  djnz SHIFBIT
  or a           ; NZ: valid mask
  ret

; HL shifted right two places (SRLHL2)
; or one (SRLHL). Changes F.

SRLHL2:
  srl h
  rr l

SRLHL:
  srl h
  rr l
  ret

; Test CURDRV's bit. LOGTEST loads
; LOGINV's 16-bit value into DE. VTEST
; takes that value directly and
; preserves DE. Return NZ if set or Z if
; clear. An absent login bit requires a
; rebuild at next login. Changes
; AF/B/HL.

LOGTEST:

  ld de,(LOGINV)

VTEST:
  call DRVMASK   ; HL=current drive bit
  ld a,l
  and e
  ld l,a
  ld a,h         ; high eight drives
  and d
  or l           ; NZ: drive bit set
  ret

; VCLR clears CURDRV's bit in the
; two-byte vector at HL. Save its
; address over DRVMASK and form BC as
; the complemented drive mask. Changes
; AF/BC/HL.
; ANDV applies input BC as a keep mask
; to both bytes at HL. Changes AF/HL.
; Both entries update the vector in
; place.

VCLR:
  push hl        ; keep vector address
  call DRVMASK
  ld a,l         ; complement low mask
  cpl
  ld c,a
  ld a,h         ; complement high mask
  cpl
  ld b,a
  pop hl

ANDV:
  ld a,(hl)      ; A..H byte
  and c
  ld (hl),a
  inc hl
  ld a,(hl)      ; I..P byte
  and b
  ld (hl),a
  ret

; Set CURDRV's bit in the two-byte
; vector at HL. Save the address across
; DRVMASK and OR its DE mask into both
; bytes. Keep other bits. Changes
; AF/B/DE/HL. VSETDE takes the mask in
; DE and changes only AF and HL.

VSET:
  push hl        ; keep vector address
  call DRVMASK
  ex de,hl       ; DE=current drive bit
  pop hl

VSETDE:
  ld a,(hl)      ; A..H byte
  or e
  ld (hl),a
  inc hl
  ld a,(hl)      ; I..P byte
  or d
  ld (hl),a
  ret

; Form HL=1<<drive for a valid drive
; 0..15. DRVMASK reads CURDRV. MASKA
; takes A directly. Return A=drive,
; preserving C/DE. Changes B/F. Drive 0
; needs no loop. No input validation is
; performed here.

DRVMASK:
  ld a,(CURDRV)

MASKA:
  ld b,a         ; drive shift count
  ld hl,1        ; drive A bit
  or a
  ret z          ; drive 0: no shift

MASKLOOP:
  add hl,hl
  djnz MASKLOOP
  ret

; RONZ returns NZ when CURDRV is
; read-only in ROVEC, using VTEST. CHKRO
; returns only when writable. Otherwise
; enter BDERR with ERRRO and error 2.
; The internal caller is not resumed,
; including under returned-error policy.
; Changes AF/B/DE/HL.

RONZ:
  ld de,(ROVEC)  ; software/mount R/O
  jr VTEST       ; VTEST preserves DE

CHKRO:
  call RONZ
  ret z
  ld hl,ERRRO
  ld b,2         ; error 2: drive R/O
  jr BDERR

; End the function through BDERR with
; HL=ERRSEL and B=4. Error policy
; chooses return to the program or
; abort. The internal caller is not
; resumed.

SELFAIL:
  ld hl,ERRSEL
  ld b,4         ; error 4: select
  jr BDERR
