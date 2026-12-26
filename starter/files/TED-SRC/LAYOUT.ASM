; One synchronous layout of up to 23
; text rows. Flags bit0=boundaries
; valid, bit1=cursor column valid.
; Tagged anchors store near-left offsets
; or exact short-line end columns. No
; terminal or BDOS calls occur here.
; The presenter writes screen output
; and tracks the shown state.
; EditorLayoutCodeStart

layCodSt:

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry
; EditorLayoutReset

layRes:

  ld a,(LayFla)
  and 4
  ld (LayFla),a
  xor a
  ld (LayRowCo),a
  ret

; Invalidate the cached absolute
; top-line number when an accepted edit
; at or before Top can shift the byte
; offset of the viewport. This includes
; ordinary character edits: even without
; a Newline, changing the document
; length moves every later Newline
; relative to the unchanged Top offset.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,DE,HL
; EditorLayoutCheckTopLine

layTopch:

  ld a,(DocPenCh)
  or a
  ret z
  cp 2
  jr nc,.topIn
  ld hl,(DocChaSt)
  ld de,(Top)
  rst $28
  jr c,.topIn
  jr z,.topIn
  ret

; EditorLayoutTopLineInvalidate

.topIn:

  ld hl,LayFla
  res 2,(hl)     ; Top line cache.
  ret

; Count LF bytes in the half-open
; logical range HL..DE, at most to the
; end. Each span from docReaSp is
; searched with CPIR, ScratchA holding
; the range's end and ScratchB the
; count.
; The returned BC is the number of line
; transitions when the caller supplies
; line-aligned endpoints.
;@ROUTINE in DE,HL out BC clobbers A,DE,HL
; EditorLayoutCountLines

layCount:

  ld (ScratchA),de
  ld bc,0
  ld (ScratchB),bc

; EditorLayoutCountLinesLoop

.ctlo:

  ld de,(ScratchA)
  ex de,hl
  or a
  sbc hl,de      ; Bytes left to count.
  jr z,.cten
  push hl
  push de        ; The position.
  ex de,hl
  call docReaSp
  pop de
  ex (sp),hl     ; The span's address
                 ; kept, bytes left.
  jr c,.ctef     ; The document's end.
  sbc hl,bc
  jr nc,.ctwh    ; The whole span.
  add hl,bc
  ld b,h         ; Only the bytes left.
  ld c,l

.ctwh:
  ex de,hl
  add hl,bc      ; The next position,
  ex (sp),hl     ; kept for the next
  ld a,10        ; span.

; EditorLayoutCountLinesFind

.ctfi:
  cpir
  jr nz,.ctnx    ; No more LFs here.
  ld de,(ScratchB)
  inc de
  ld (ScratchB),de
  jp pe,.ctfi    ; Bytes left after it.

; EditorLayoutCountLinesNext

.ctnx:
  pop hl
  jr .ctlo

; EditorLayoutCountLinesEnd

.ctef:
  pop hl

.cten:
  ld bc,(ScratchB)
  ret

; Refresh the cached zero-based line
; number for Top. A valid cache permits
; counting only the crossed range, or
; from the start when that is nearer. A
; cold or invalid cache requires a count
; from the document's start once.

; The invariant: while bit 2 of LayFla
; is set, LayTopLi is the number of LFs
; before the Top that layTopup last
; brought it to, and LayOriTo holds that
; Top whenever layTopup runs. layPre
; sets LayOriTo to Top after ensVie, and
; nothing else moves LayOriTo but as
; below. While bit 2 is clear, LayTopLi
; is neither read nor written but where
; the bit is set with it. ensVie's
; one-pass walk first brings the cache
; to the old Top, adds the lines it
; crossed and skips its own layTopup,
; so no line counts twice; it sets
; LayOriTo to the old Top, so that
; layPre sees Top move and rebuilds,
; setting LayOriTo to Top before any
; layTopup runs. edTop, for ^L and the
; start, sets LayTopLi and LayOriTo
; together from the line it knows, and
; clears the rows so that layPre
; rebuilds them.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorLayoutUpdateTopLine

layTopup:

  ld a,(LayFla)
  and 4
  jr z,.topCo
  ld hl,(Top)
  ld de,(LayOriTo)
  rst $28
  jr z,.topSe
  jr c,.topBa
  ld hl,(LayOriTo)
  ld de,(Top)
  call layCount
  ld hl,(LayTopLi)
  add hl,bc
  ld (LayTopLi),hl
  jr .topSe

; EditorLayoutTopLineBackward: from the
; start when Top is nearer it, twice
; Top below OriginTop.

.topBa:

  ld hl,(Top)
  add hl,hl
  jr c,.topBy
  sbc hl,de
  jr c,.topCo

.topBy:
  ld hl,(Top)
  ld de,(LayOriTo)
  call layCount
  ld hl,(LayTopLi)
  or a
  sbc hl,bc
  ld (LayTopLi),hl
  jr .topSe

; EditorLayoutTopLineCold

.topCo:

  ld hl,0
  ld de,(Top)
  call layCount
  ld (LayTopLi),bc

; EditorLayoutTopLineSet

.topSe:

  ld hl,LayFla
  set 2,(hl)     ; Top line cache.
  ret

; Read boundary[A],
; A=0..23. BC survives.
;@ROUTINE in A out A,HL clobbers carry,zero,sign,parity,halfCarry,DE
; EditorLayoutBoundary

layBou1:
  add a,a
  ld e,a
  ld d,0
  ld hl,LayBou
  add hl,de
  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl
  ret

; Address of the three-byte anchor for
; row A=0..22. BC survives.
;@ROUTINE in A out A,HL clobbers carry,zero,sign,parity,halfCarry,DE
; EditorLayoutAnchorAddress

layAncAd:

  ld e,a
  add a,a
  add a,e
  ld e,a
  ld d,0
  ld hl,LayAnc
  add hl,de
  ret

; Cache lookup: HL logical offset -> HL
; line start, A row, carry clear on hit.
; Miss preserves input HL with carry
; set. BC survives every path.
;@ROUTINE in HL out A,HL,carry,zero clobbers sign,parity,halfCarry,DE
; EditorLayoutFindLine

layFinLi:

  ld a,(DocPenCh)
  or a
  jr nz,layFinIm

; EditorLayoutFindOldLine

layFinOl:

  push bc
  ld (LayScaPo),hl
  ld a,(LayFla)
  and 1
  jr z,.finMi
  ld a,(LayRowCo)
  ld b,a         ; B: the rows
  ld c,0         ; C: the row tried

; EditorLayoutFindLoop

.finLo:

  ld a,c
  call layBou1
  ld de,(LayScaPo)
  rst $28
  jr c,.finNe
  jr nz,.finMi

; EditorLayoutFindNextBound

.finNe:

  ld a,c
  inc a
  call layBou1
  ld de,(LayScaPo)
  rst $28
  jr c,.finAd
  jr nz,layFinHi

; Equal next-boundary belongs to the
; following logical line.

  ld a,c
  inc a
  cp b
  jr nz,.finAd
  ld a,c
  call layBou1
  ld de,(LayScaPo)
  rst $28
  jr z,layFinHi
  ex de,hl
  dec hl
  rst $20
  cp 10
  jr z,.finMi
  jr layFinHi

; EditorLayoutFindAdvance

.finAd:

  inc c
  ld a,c
  cp b
  jr nz,.finLo

; EditorLayoutFindMiss

.finMi:

  ld hl,(LayScaPo)
  pop bc

; EditorLayoutFindImmediateMiss

layFinIm:

  scf
  ret

; EditorLayoutFindHit

layFinHi:

  ld a,c
  call layBou1
  ld a,c
  pop bc
  or a
  ret

; Cached next-line lookup. Z means cache
; hit, carry then indicates logical EOF.
; NZ means miss and the caller must use
; its raw scan; BC survives.
;@ROUTINE in HL out A,HL,carry,zero clobbers sign,parity,halfCarry,DE
; EditorLayoutNextLine

layNexLi:

; EOF is already the final empty line
; when the document ends in LF. Its
; preceding LF does not create another
; line beyond this offset.

  ld de,(Length)
  push hl
  rst $28
  pop hl
  jr c,.nexLo
  jr nz,.nexMi
  jr .nexEn

; EditorLayoutNextLookup

.nexLo:

  call layFinLi
  jr c,.nexMi
  inc a
  call layBou1
  push hl
  ld de,(Length)
  or a
  sbc hl,de
  pop hl
  jr nz,.nexHi
  ld a,h
  or l
  jr z,.nexEn
  dec hl
  rst $20
  inc hl
  cp 10
  jr nz,.nexEn

; EditorLayoutNextHit

.nexHi:

  xor a
  ret

; EditorLayoutNextEnd

.nexEn:

  xor a
  scf
  ret

; EditorLayoutNextMiss

.nexMi:

  ld a,1
  or a
  ret

; Set scan column to scan column+one
; character's visual width, A=byte.
;@ROUTINE in A out A,carry,zero clobbers sign,parity,halfCarry,HL
; EditorLayoutAdvanceColumn

layAdvCo:

  cp 9
  ld hl,(LayScaCo)
  jr z,.advTa
  inc hl
  ld (LayScaCo),hl
  ld a,h
  or l
  ret nz
  jr .advCa

; EditorLayoutAdvanceTab

.advTa:

  call navNexTa
  ld (LayScaCo),hl
  ret nc

; EditorLayoutAdvanceCarry

.advCa:

  ld a,(LayScaCo+2)
  inc a
  ld (LayScaCo+2),a
  ret

; Compare full scan column against
; current horizontal origin.
; Carry=column<H.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,DE,HL
; EditorLayoutCompareHorizontal

layComHo:

  ld a,(HorHig)
  ld d,a
  ld a,(LayScaCo+2)
  cp d
  ret nz
  ld hl,(LayScaCo)
  ld de,(Hor)
  rst $28
  ret

; Return row A's anchor in HL and its
; 24-bit column in A:DE. Carry means
; blank. RowEnd is the logical content
; end excluding LF/CRLF. The anchor is
; normalised to current Horizontal;
; Prepare updates every row before
; publishing OriginH.
;@ROUTINE in A out A,HL,DE,carry,zero clobbers sign,parity,halfCarry,BC
; EditorLayoutGetRow

layGetRo:

  ld (LayInd),a
  ld b,a
  ld a,(LayRowCo)
  cp b
  jp z,.blaAb
  jp c,.blaAb
  ld a,b
  call layBou1
  ld (ScratchA),hl
  ld a,(LayInd)
  inc a
  call layBou1
  ld (LayRowEn),hl
  ld de,(ScratchA)
  or a
  sbc hl,de
  jr z,.endRe
  ld hl,(LayRowEn)
  dec hl
  rst $20
  cp 10
  jr nz,.endRe
  ld (LayRowEn),hl
  ld de,(ScratchA)
  or a
  sbc hl,de
  jr z,.endRe
  ld hl,(LayRowEn)
  dec hl
  rst $20
  cp 13
  jr nz,.endRe
  ld (LayRowEn),hl

; EditorLayoutEndReady

.endRe:

  ld a,(LayInd)
  call layAncAd
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld a,(hl)
  cp $FF
  jr z,.ancCo
  bit 7,a
  jr nz,.ancEn
  ld (LayScaPo),de
  ld e,a
  ld d,0
  ld hl,(LayOriHo)
  or a
  sbc hl,de
  ld (LayScaCo),hl
  ld a,(LayOriHo+2)
  sbc a,0
  ld (LayScaCo+2),a
  jr .seeDi

; EditorLayoutAnchorEnd

.ancEn:

  and 7
  ld (LayScaCo+2),a
  ld (LayScaCo),de
  ld hl,(LayRowEn)
  ld (LayScaPo),hl
  jr .seeDi

; EditorLayoutAnchorCold

.ancCo:

  ld hl,(ScratchA)
  ld (LayScaPo),hl
  ld hl,0
  ld (LayScaCo),hl
  xor a
  ld (LayScaCo+2),a

; EditorLayoutSeekDirection

.seeDi:

  call layComHo
  jr c,.seeFo
  jr z,.seeFo

; EditorLayoutSeekBackward

.seeBa:

  ld hl,(LayScaPo)
  dec hl
  ld (LayScaPo),hl
  rst $20
  cp 9
  jr z,.bacTa
  ld hl,(LayScaCo)
  ld de,1
  or a
  sbc hl,de
  ld (LayScaCo),hl
  ld a,(LayScaCo+2)
  sbc a,0
  ld (LayScaCo+2),a
  jr .bacCo

; EditorLayoutBackTab

.bacTa:

; Recover the tab's start from the
; preceding printable run modulo8. This
; occurs during a cold backward-tab
; lookup rather than every keypress.

  ld hl,(LayScaPo)
  ld b,0

; EditorLayoutBackTabLoop

.bact2:

  ld de,(ScratchA)
  push hl
  or a
  sbc hl,de
  pop hl
  jr z,.bact1
  dec hl
  rst $20
  cp 9
  jr z,.bact1
  inc b
  jr .bact2

; EditorLayoutBackTabColumn

.bact1:

  ld a,b
  and 7
  ld b,a
  ld a,8
  sub b
  ld e,a
  ld d,0
  ld hl,(LayScaCo)
  or a
  sbc hl,de
  ld (LayScaCo),hl
  ld a,(LayScaCo+2)
  sbc a,0
  ld (LayScaCo+2),a

; EditorLayoutBackCompare

.bacCo:

  call layComHo
  jr c,.seeFo
  jr nz,.seeBa

; EditorLayoutSeekForward

.seeFo:

  ld hl,(LayScaPo)
  ld de,(LayRowEn)
  or a
  sbc hl,de
  jr z,.stoEn

; Save the start column; the next
; boundary must exceed H to cover it.

  ld hl,(LayScaCo)
  push hl
  ld a,(LayScaCo+2)
  push af
  ld hl,(LayScaPo)
  rst $20
  call layAdvCo
  call layComHo
  jr c,.seeTa
  jr z,.seeTa
  pop af
  ld (LayScaCo+2),a
  pop hl
  ld (LayScaCo),hl
  jr .stoNo

; EditorLayoutSeekTake

.seeTa:

  pop af
  pop hl
  ld hl,(LayScaPo)
  inc hl
  ld (LayScaPo),hl
  jr .seeFo

; EditorLayoutStoreNormal

.stoNo:

  ld hl,(Hor)
  ld de,(LayScaCo)
  or a
  sbc hl,de
  ld b,l
  ld a,(LayInd)
  call layAncAd
  ld de,(LayScaPo)
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ld (hl),b
  or a
  jr .rowRe

; EditorLayoutStoreEnd

.stoEn:

  ld a,(LayInd)
  call layAncAd
  ld de,(LayScaCo)
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ld a,(LayScaCo+2)
  or $80
  ld (hl),a
  scf

; EditorLayoutRowReturn

.rowRe:

  ld hl,(LayScaPo)
  ld de,(LayScaCo)
  ld a,(LayScaCo+2)
  ret

; EditorLayoutBlankAbsent

.blaAb:

  ld hl,(Length)
  ld (LayRowEn),hl
  ld de,0
  xor a
  scf
  ret
