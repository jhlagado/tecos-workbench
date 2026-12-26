; TED layout routines from layCurc1.

; 24-bit cursor column. Warm local
; operations scan from a near-left row
; anchor; distant jumps/cache misses use
; the original, explicit
; cold navigation scan.
;@ROUTINE out A,HL,carry,zero clobbers sign,parity,halfCarry,BC,DE
; EditorLayoutCursorColumn

layCurc1:

  ld a,(DocPenCh)
  or a
  jr nz,.curCo
  ld a,(LayFla)
  and 2
  jr z,.curLo
  ld hl,(LayCur)
  ld de,(Cursor)
  rst $28
  jr z,.curCa

; EditorLayoutCursorLocate

.curLo:

  ld hl,(Cursor)
  call layFinLi
  jr c,.curCo
  ld (LayCurRo),a
  call layGetRo

; GetRow has already loaded
; ScanPointer/ScanColumn.

  ld hl,(Cursor)
  ld de,(LayScaPo)
  rst $28
  jr c,.curCo

; EditorLayoutCursorScan

.curSc:

  ld hl,(LayScaPo)
  ld de,(Cursor)
  rst $28
  jr z,.curs1
  ld hl,(LayScaPo)
  rst $20
  call layAdvCo
  ld hl,(LayScaPo)
  inc hl
  ld (LayScaPo),hl
  jr .curSc

; EditorLayoutCursorScanDone

.curs1:

  ld hl,(LayScaCo)
  ld a,(LayScaCo+2)
  jr .curSt

; EditorLayoutCursorCold

.curCo:

  call navCurc1
  push af
  ld a,$FF
  ld (LayCurRo),a
  pop af

; EditorLayoutCursorStore

.curSt:

  ld (LayCol),hl
  ld (LayCol+2),a
  ld hl,(Cursor)
  ld (LayCur),hl
  ld hl,LayFla
  set 1,(hl)

; EditorLayoutCursorCached

.curCa:

  ld hl,(LayCol)
  ld a,(LayCol+2)
  or a
  ret

; Write boundary A from DE; public
; consumers only read boundary storage.
;@ROUTINE in A,DE out A,HL clobbers carry,zero,sign,parity,halfCarry
; EditorLayoutWriteBoundary

layWriBo:

  add a,a
  ld l,a
  ld h,0
  push de
  ld de,LayBou
  add hl,de
  pop de
  ld (hl),e
  inc hl
  ld (hl),d
  ret

; Cold boundary discovery uses raw line
; scans exactly once per visible line.
; RowCount distinguishes a valid
; trailing empty line from
; absent screen rows.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorLayoutBuild

layBui:

  ld a,(LayFla)
  and 4
  ld (LayFla),a
  xor a
  ld (LayInd),a
  ld de,(Top)
  call layWriBo

; EditorLayoutBuildRow

.buiRo:

  ld a,(LayInd)
  call layBou1
  call navNexLi
  push af
  ex de,hl
  ld a,(LayInd)
  inc a
  call layWriBo
  pop af
  jr c,.buiDo
  ld a,(LayInd)
  inc a
  ld hl,TexRows
  cp (hl)
  jr z,.buiFu
  ld (LayInd),a
  jr .buiRo

; EditorLayoutBuildDone

.buiDo:

  ld a,(LayInd)
  inc a

; EditorLayoutBuildFull

.buiFu:

  ld (LayRowCo),a
  ld hl,LayAnc
  ld de,LayAnc+1
  ld bc,68
  ld (hl),$FF
  ldir
  ld hl,(Top)
  ld (LayOriTo),hl
  ld a,(LayFla)
  and 4
  or 1
  ld (LayFla),a
  ret

; Apply one no-Newline change to old
; byte anchors. The active line start
; has left affinity; later boundaries
; move by byte delta. END words are
; columns, never offsets. An active
; anchor after an arbitrary edit is
; rediscovered.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorLayoutAdjustSingle

layAdjSi:

  ld hl,(DocChaIn)
  ld de,(DocChaRe)
  rst $28
  ld (LayDel),hl
  ld b,h
  ld c,l         ; BC: the delta
  ld a,(LayFir)
  ld e,a
  ld a,(LayRowCo)
  sub e          ; A: rows to move
  ld l,e
  ld h,0
  add hl,hl
  ld de,LayBou+2
  add hl,de

; EditorLayoutAdjustBoundary

.adjBo:

  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl
  add hl,bc
  ex de,hl
  ld (hl),d
  dec hl
  ld (hl),e
  inc hl
  inc hl
  dec a
  jr nz,.adjBo

; EditorLayoutAdjustAnchors

.adja1:

  ld a,(LayFir)
  ld (LayInd),a

; EditorLayoutAdjustAnchor

.adjAn:

  ld a,(LayInd)
  call layAncAd
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld a,(LayInd)
  ld b,a
  ld a,(LayFir)
  cp b
  jr nz,.adjLa
  bit 7,(hl)
  jr nz,.invAn
  push hl
  ex de,hl
  ld de,(DocChaSt)
  rst $28
  pop hl
  jr c,.adjNe
  jr z,.adjNe

; EditorLayoutInvalidateAnchor

.invAn:

  ld (hl),$FF
  jr .adjNe

; EditorLayoutAdjustLater

.adjLa:

  bit 7,(hl)
  jr nz,.adjNe
  push hl
  ex de,hl
  ld de,(LayDel)
  add hl,de
  ex de,hl
  pop hl
  dec hl
  ld (hl),d
  dec hl
  ld (hl),e

; EditorLayoutAdjustNext

.adjNe:

  ld a,(LayInd)
  inc a
  ld (LayInd),a
  ld b,a
  ld a,(LayRowCo)
  cp b
  jr nz,.adjAn
  ld hl,LayFla
  res 1,(hl)
  ret

; One-line scroll. With valid
; boundaries, no pending document change
; and no damage yet, a cursor whose line
; is the one just below the cached rows
; (the last row full) or just above them
; moves the view by one line: the cached
; boundaries and anchors shift a row,
; one new line is scanned, Top moves,
; and LayScrmv records the move for
; Prepare (4 text up, 5 down) with
; LayFir the row to draw. NC then, with
; B the cursor's row; carry with nothing
; changed otherwise. OriginTop stays
; until Prepare, so the top-line count
; crosses just the one line.
;@ROUTINE out A,B,carry,zero clobbers sign,parity,halfCarry,C,DE,HL
; EditorLayoutScroll

layScrl:

  ld a,(LayFla)
  and 1
  jp z,.scNo
  ld a,(LayDam)
  ld hl,DocPenCh
  or (hl)
  jp nz,.scNo
  ld hl,(Top)
  ld de,(LayOriTo)
  rst $28
  jp nz,.scNo
  ld hl,(Cursor)
  call navLinSt
  ld (ScratchA),hl
  ld a,(LayRowCo)
  ld hl,TexRows
  cp (hl)
  jr nz,.scUp
  call layBou1
  ld de,(ScratchA)
  rst $28
  jr nz,.scUp

; Down: rows 1..T become 0..T-1 and the
; line after the last is scanned.

  ld a,(TexRows)
  add a,a
  ld c,a
  ld b,0
  ld hl,LayBou+2
  ld de,LayBou
  ldir
  call layScAn
  ld hl,LayAnc+3
  ld de,LayAnc
  ldir
  ex de,hl
  call layScInv
  ld a,(TexRows)
  dec a
  push af
  call layBou1
  ld de,LayFla   ; the half-shifted
                 ; cache must not
                 ; supply lookups
  ex de,hl
  res 0,(hl)
  ex de,hl
  call navNexLi
  ld de,LayFla
  ex de,hl
  set 0,(hl)
  ex de,hl
  ex de,hl
  ld a,(TexRows)
  call layWriBo
  ld hl,(LayBou)
  pop bc         ; B = T-1, the new row
                 ; containing the cursor
  ld a,4
  jr .scDo

; EditorLayoutScrollUp

.scUp:

  ld hl,(ScratchA)
  call navNexLi
  jr c,.scNo
  ld de,(Top)
  rst $28
  jr nz,.scNo

; Up: rows 0..n-1 become 1..n, n =
; min(RowCount + 1, T).

  ld a,(LayRowCo)
  inc a
  ld hl,TexRows
  cp (hl)
  jr c,.scun
  ld a,(hl)

; EditorLayoutScrollUpCount

.scun:

  ld (LayRowCo),a
  add a,a
  ld c,a
  ld b,0
  ld hl,LayBou-1
  add hl,bc
  ld d,h
  ld e,l
  inc de
  inc de
  lddr
  call layScAn
  ld hl,LayAnc-1
  add hl,bc
  ld d,h
  ld e,l
  inc de
  inc de
  inc de
  lddr
  ld hl,LayAnc
  call layScInv
  ld hl,(ScratchA)
  ld (LayBou),hl
  ld b,0
  ld a,5

; EditorLayoutScrollDone

.scDo:

  ld (Top),hl
  ld (LayScrmv),a
  ld a,b
  ld (LayFir),a
  or a           ; carry clear
  ret

; EditorLayoutScrollNo

.scNo:

  scf
  ret

; BC = bytes in the
; anchors of rows 0..T-2.
;@ROUTINE out BC clobbers A,carry,zero,sign,parity,halfCarry
; EditorLayoutScrollAnchors

layScAn:

  ld a,(TexRows)
  dec a
  ld c,a
  add a,a
  add a,c
  ld c,a
  ld b,0
  ret

; Mark the anchor at HL unknown, as a
; cold build does.
;@ROUTINE in HL clobbers HL
; EditorLayoutScrollInvalidate

layScInv:

  ld (hl),$FF
  inc hl
  ld (hl),$FF
  inc hl
  ld (hl),$FF
  ret

; Prepare layout and return A damage:0
; cursor/status only,1 one row,2 suffix,
; 3 full text rectangle, 4 or 5 view
; moved up or down a line with only row
; B new (reported only while the shadow
; screen is on); B first affected row.
; No screen output occurs here.
;@ROUTINE out A,B,carry,zero clobbers sign,parity,halfCarry,C,DE,HL
; EditorLayoutPrepare

layPre:

  call layTopch
  xor a
  ld (LayDam),a
  ld (LayFir),a
  ld a,(LayFla)
  and 1
  jr z,.preFu
  ld a,(DocPenCh)
  cp 2
  jr nc,.preFu
  or a
  jr z,.preVi
  ld a,(DocChaFl)
  and 1
  jr z,.preFu
  ld hl,(DocChaSt)
  call layFinOl
  jr c,.preFu
  ld (LayFir),a
  ld a,(DocChaFl)
  and 2
  jr nz,.preSu
  ld a,1
  ld (LayDam),a
  call layAdjSi
  call docAckCh

; EditorLayoutPrepareViewport

.preVi:

  call ensVie
  ld a,(LayScrmv)
  or a
  jr z,.prev1
  ld (LayDam),a
  xor a
  ld (LayScrmv),a
  ld hl,(Top)
  ld (LayOriTo),hl
  jr .cheHo

; EditorLayoutPrepareViewportMoved

.prev1:

  ld hl,(Top)
  ld de,(LayOriTo)
  rst $28
  jr z,.cheHo
  ld a,3
  ld (LayDam),a
  call layBui
  jr .nor

; EditorLayoutPrepareSuffix

.preSu:

  ld a,2
  ld (LayDam),a
  call laySav    ; the old rows, for
                 ; rows that only move
  jr .preCo

; EditorLayoutPrepareFull

.preFu:

  ld a,3
  ld (LayDam),a

; EditorLayoutPrepareCold

.preCo:

  ld a,(LayFla)
  and 4
  ld (LayFla),a
  call ensVie
  ld hl,(Top)
  ld de,(LayOriTo)
  rst $28
  jr z,.colBu
  call rmScrl    ; one line, as Enter on
                 ; the bottom row moves
                 ; it
  jr nc,.colBu
  ld a,3
  ld (LayDam),a

; EditorLayoutColdBuild

.colBu:

  call layBui
  call docAckCh
  jr .norCh

; EditorLayoutCheckHorizontal

.cheHo:

  ld a,(HorHig)
  ld b,a
  ld a,(LayOriHo+2)
  cp b
  jr nz,.horCh
  ld hl,(Hor)
  ld de,(LayOriHo)
  rst $28
  jr z,.pre1

; EditorLayoutHorizontalChanged

.horCh:

  ld a,3
  ld (LayDam),a
  jr .nor

; EditorLayoutNormalizeCheck

.norCh:

  ld a,(HorHig)
  ld b,a
  ld a,(LayOriHo+2)
  cp b
  jr nz,.horCh
  ld hl,(Hor)
  ld de,(LayOriHo)
  rst $28
  jr nz,.horCh

; EditorLayoutNormalize

.nor:

  xor a
  ld (LayInd),a

; EditorLayoutNormalizeRow

.norRo:

  ld a,(LayInd)
  call layGetRo
  ld a,(LayInd)
  inc a
  ld (LayInd),a
  ld b,a
  ld a,(LayRowCo)
  cp b
  jr nz,.norRo
  ld hl,(Hor)
  ld (LayOriHo),hl
  ld a,(HorHig)
  ld (LayOriHo+2),a

; EditorLayoutPrepared

.pre1:

  call docAckCh
  ld a,(LayFir)
  ld b,a
  ld a,(LayDam)
  cp 3
  jr nz,.preRe
  ld b,0

; EditorLayoutPreparedReturn

.preRe:

  or a
  ret

; EditorLayoutCodeEnd

layCodEn:
