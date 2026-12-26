; Presentation for the selected screen
; size. Every row except the last shows
; text; the last row is the status row.

; EditorAbiBase

ABIBAS    EQU   $C003

; EditorScreenCodeStart

scrCodSt:

; Select the screen size from the Tecos
; console geometry when the probe flag
; is set and the ABI table reports
; nonzero columns, otherwise from the
; configuration block. Each dimension is
; clamped to the supported range.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorSelectScreen

selScr:
  xor a
  ld (TrmIch),a
  ld (TrmSha),a  ; direct output until
                 ; the first screen
  ld hl,(CfgCol)
  ld a,(CfgFla)
  and CFGPRO
  jr z,.scrCl
  push hl
  ld hl,ABIBAS
  ld de,AbiTag
  call comExtEq
  pop hl
  jr nz,.scrCl
  ld a,(ABIMAJ)  ; Tecos's abi.inc
                 ; names the table's
                 ; bytes
  cp 6
  jr nz,.scrCl
  push hl
  ld c,TN_INFO   ; the service by its
                 ; name in abi.inc
  call TEC_SVC
  pop de
  jr c,.scrh6    ; carry: the service
                 ; failed
  ld a,l
  or a
  jr nz,.scrh7

.scrh6:
  ex de,hl
  jr .scrCl

.scrh7:
  ld a,1
  ld (TrmIch),a

; EditorSelectScreenClamp

.scrCl:
  ld a,l
  ld bc,MINCOL*256+MAXCOL
  call claSiz
  ld (Columns),a
  ld a,h
  ld bc,MINROW*256+MAXROW
  call claSiz
  dec a
  ld (TexRows),a
  ret

; Clamp A to the inclusive range B..C.
;@ROUTINE in A,BC out A,carry,zero clobbers sign,parity,halfCarry
; EditorClampSize

claSiz:
  cp b
  jr nc,.sizHi
  ld a,b

; EditorClampSizeHigh

.sizHi:
  cp c
  ret c
  ld a,c
  ret

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorRender

render:
  call layRes
  xor a
  ld (DisStaVa),a
  call trmOn     ; A full repaint
                 ; resets the shown
                 ; screen state.

; present redraws affected rows after a
; command. Layout reports damage and
; invalidates its cache separately from
; byte output. The presenter writes into
; the shadow screen and trmFlu sends the
; differences to the terminal.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorPresent

present:
  call presBody
  jp trmFlu

; EditorPresentBody

presBody:
  ld a,(DocPenCh)
  or a
  jr z,.noCh
  xor a
  ld (DisStaVa),a

; EditorPresentNoDocumentChange

.noCh:
  call layPre
  call selMrg    ; the selection's rows
  or a
  jp z,.sta
  cp 4
  jr c,.noSc
  call trmMove   ; the view moved a
                 ; line: move the
                 ; picture too
  ld a,1
  jr .par

; EditorPresentNoScroll

.noSc:
  cp 3
  jr nz,.par
  call trmCls
  xor a
  ld (DisStaVa),a
  ld b,0
  ld a,3

; EditorDisplayPartial

.par:
  ld c,a
  ld a,b
  ld (DisRow),a
  inc a
  ld d,a
  ld a,c
  cp 1
  ld a,(TexRows)
  jr nz,.endRe
  ld a,d

; EditorDisplayEndReady

.endRe:
  ld (DisEndRo),a
  ld a,c
  cp 2
  call z,rmPres  ; rows that only moved
                 ; are not rendered

; EditorDisplayRowLoop

.rowLo:
  ld a,(DisRow)
  call trmAt0
  ld a,(DisRow)
  call layGetRo
  jr c,.blaRo
  ld (RenPoi),hl
  ld (RenCol),de
  ld (RenColHi),a
  ld hl,0
  ld (RenCou),hl
  call disPaiLi
  call selEol
  ld a,(Columns)
  ld hl,RenCou
  cp (hl)
  jr z,.nexRo

; EditorDisplayBlankRow

.blaRo:
  call trmEl

; EditorDisplayNextRow

.nexRo:
  ld hl,DisRow
  inc (hl)
  ld a,(DisEndRo)
  cp (hl)
  jr nz,.rowLo
  call rmBotr    ; a new bottom row
  jr nc,.rowLo

; EditorDisplayStatus

.sta:
  ld a,(DisStaVa)
  or a
  jr z,.refSt
  ld a,(Flags)
  and FLADIR
  ld b,a
  ld a,(DisLasFl)
  cp b
  jr nz,.refSt
  ld a,(Status)
  ld b,a
  ld a,(DisLasSt)
  cp b
  jr nz,.refSt
  ld hl,(Cursor)
  ld de,(DisLasCu)
  rst $28
  jr nz,.refSt
  jp posCur

; EditorDisplayRefreshStatus

.refSt:
  ld a,(Flags)
  and FLADIR
  ld (DisLasFl),a
  ld a,(Status)
  ld (DisLasSt),a
  ld a,1
  ld (DisStaVa),a
  jp renSta

; Each row starts from a cached
; near-left anchor and stops at its
; known content end or the screen width.
; Hidden suffixes and whole prefixes are
; not read.
; EditorDisplayPaintLine

disPaiLi:
  ld a,(Columns)
  ld hl,RenCou
  cp (hl)
  ret z
  ld hl,(RenPoi)
  ld de,(LayRowEn)
  or a
  sbc hl,de
  ret nc
  ld hl,(RenPoi)
  rst $20
  ret c
  cp 9
  jr z,.tab
  call selAtt
  call renCel
  jr .adv

; EditorDisplayTab

.tab:
  ld hl,(RenCol)
  call navNexTa
  ld (ScratchB),hl

; EditorDisplayTabLoop

.tabLo:
  ld a,' '
  call selAtt
  call renCel
  ld a,(Columns)
  ld hl,RenCou
  cp (hl)
  ret z
  ld hl,(RenCol)
  ld de,(ScratchB)
  or a
  sbc hl,de
  jr nz,.tabLo

; EditorDisplayAdvance

.adv:
  ld hl,(RenPoi)
  inc hl
  ld (RenPoi),hl
  jr disPaiLi

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorEnsureViewport

ensVie:

; A valid viewport already records the
; cursor's row. Avoid walking the same
; row boundaries again through repeated
; cache lookups.

  ld hl,(Top)
  ld de,(LayOriTo)
  rst $28
  jr nz,.dis

; A cursor at or past the start of the
; line after a full set of cached rows
; is below them: skip the lookup that
; would walk every row to find that out.
; A boundary at the end of the document
; is checked by the lookup, which tests
; whether it forms a separate line.

  ld a,(LayRowCo)
  ld hl,TexRows
  cp (hl)
  jr nz,.look
  call layBou1
  ld de,(Length)
  rst $28
  jr nc,.look
  add hl,de
  ex de,hl
  ld hl,(Cursor)
  rst $28
  jr nc,.dis

; EditorEnsureLookup

.look:
  ld hl,(Cursor)
  call layFinLi
  jr c,.dis
  ld b,a
  jp .rowRe

; EditorEnsureDiscover

.dis:

; A move of one line past either end of
; the cached rows shifts the cache
; instead; that needs the shadow screen
; to move the picture.

  ld a,(TrmSha)
  or a
  jr z,.disco
  call layScrl
  jp nc,.rowRe

; EditorEnsureDiscoverCold

.disco:

; Once outside the cached viewport,
; repeated lookups cannot help the cold
; walk. Rebuild after discovery instead
; of probing each row.

  call layRes
  ld hl,(Cursor)
  call navLinSt
  ld (ScratchA),hl
  ld de,(Top)
  rst $28
  jr nc,.walk
  ld hl,(ScratchA)
  ld (Top),hl    ; Above Top: its line
  ld b,0         ; is the top row.
  jr .rowRe

; EditorEnsureWalk: one pass from Top to
; the cursor's line, n lines, holding
; the last TexRows-1 line starts in
; LayBou as a ring, ScratchB its end.
; With n at most TexRows-1, Top stands
; and the cursor is on row n. Further,
; the new Top is the line TexRows-1
; before the cursor's, whose start is
; in the slot the next line would take.

.walk:
  ld a,(TexRows)
  dec a
  add a,a
  ld l,a
  ld h,0
  ld de,LayBou
  add hl,de
  ld (ScratchB),hl
  ld hl,(Top)
  ld bc,0        ; The lines walked.

; EditorEnsureWalkLine: HL a line
; start, DE its slot.

.wlk1:
  push de
  ld de,(ScratchA)
  rst $28
  add hl,de
  pop de
  jr z,.wlk3     ; The cursor's line.
  push hl
  push de
  call navNexLi  ; BC survives.
  pop de
  ex (sp),hl     ; The next line kept.
  jr c,.wlkF     ; A failed read: stop
                 ; there, as before.
  ex de,hl
  ld (hl),e      ; The line's start in
  inc hl         ; its slot, once the
  ld (hl),d      ; step from it is
  inc hl         ; made.
  ld de,(ScratchB)
  rst $28
  add hl,de
  jr nz,.wlk2
  ld hl,LayBou   ; Past the ring's end:
                 ; its first slot.

.wlk2:
  ex de,hl
  pop hl
  inc bc
  jr .wlk1

.wlkF:
  pop hl

; EditorEnsureWalked: BC lines, DE the
; slot holding the new Top if any.

.wlk3:
  ld a,(TexRows)
  dec a
  ld h,a         ; TexRows-1 for the
  ld a,b         ; row.
  or a
  jr nz,.far
  ld a,h
  cp c
  jr c,.far
  ld b,c         ; Within a screen: Top
  jr .rowRe      ; stands.

; The cache comes to the old Top, then
; past the lines from it to the new
; one, n less TexRows-1: those lines
; are counted once, and the layTopup
; after .rowRe is skipped. LayBou now
; holds the ring, so LayOriTo takes the
; old Top, which the new one never is:
; layPre always rebuilds the rows.

.far:
  push de
  push hl
  push bc
  call layTopup
  pop hl         ; n.
  pop de
  ld e,d
  ld d,0         ; TexRows-1.
  rst $28
  ld bc,(LayTopLi)
  add hl,bc
  ld (LayTopLi),hl
  ld hl,(Top)
  ld (LayOriTo),hl
  ld b,e         ; Its row.
  pop hl
  ld e,(hl)      ; The slot: the new
  inc hl         ; Top.
  ld d,(hl)
  ld (Top),de
  jr .rowTo

; EditorEnsureRowReady: B the cursor's
; row, Top final. The top-line cache
; follows Top before the column, whose
; scan takes ScratchA.

.rowRe:
  push bc
  call layTopup
  pop bc

.rowTo:
  ld a,b
  ld (CurScrRo),a
  call navCurCo
  ld c,a
  ld a,(Columns)
  ld e,a
  ld d,0
  ld a,c
  or a
  jr nz,.hor
  push hl
  sbc hl,de
  pop hl
  jr c,.noHor

; EditorEnsureHorizontal

.hor:

; Keep the cursor in the final column:
; Hor = column-(width-1).

  dec de
  rst $28
  ld (Hor),hl
  ld a,c
  sbc a,0
  ld (HorHig),a
  ex de,hl
  jr .colRe

; EditorEnsureNoHorizontal

.noHor:
  xor a
  ld (HorHig),a
  ld de,0
  ld (Hor),de

; EditorEnsureColumnReady

.colRe:
  ld a,l
  ld (CurScrCo),a
  ret

; Render one visual cell in A when it
; lies in the horizontal viewport.
;@ROUTINE in A out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorRenderCell

renCel:
  ld (ScratchC),a
  ld a,(HorHig)
  ld d,a
  ld a,(RenColHi)
  cp d
  jr c,.celAd
  jr nz,.celVi
  ld hl,(RenCol)
  ld de,(Hor)
  push hl
  or a
  sbc hl,de
  pop hl
  jr c,.celAd

; EditorRenderCellVisible

.celVi:
  ld a,(Columns)
  ld d,a
  ld a,(RenCou)
  cp d
  jr nc,.celAd
  ld a,(ScratchC)
  call trmChr
  ld hl,(RenCou)
  inc hl
  ld (RenCou),hl

; EditorRenderCellAdvance

.celAd:
  ld hl,(RenCol)
  inc hl
  ld (RenCol),hl
  ld a,h
  or l
  ret nz
  ld a,(RenColHi)
  inc a
  ld (RenColHi),a
  ret
