; The selection and the clipboard. Shift
; with a move key holds the cursor's
; place as the anchor and moves; the
; selection is the text between them.
; Selected cells render reversed (bit 7)
; and a selected line end as a reversed
; space. A move without Shift, ESC, Find
; or Replace drops it; typing, Enter and
; the deletions replace it. ^C copies it
; to CLIP.TXT on SYSTEM, ^X
; cuts it, ^V pastes the file at the
; cursor. CLIP.TXT is plain text with a
; ^Z after the last byte.

; Start at zero with the far end fixed.
; Redraw the whole selected range.

selAll:
  ld hl,(Length)
  ld a,h
  or l
  jp z,comRen
  ld (SelAnc),hl
  ld (SelOld),hl
  ld hl,0
  ld (Cursor),hl
  ld a,1
  ld (SelOn),a
  call selAft
  call navHorDo
  jp comRen

; Before a move: hold the anchor when
; Shift starts a selection, or drop the
; selection on a plain move. E is kept.
;@ROUTINE clobbers A,carry,zero,sign,parity,halfCarry,HL

selBef:

  ld hl,(Cursor)
  ld (SelOld),hl
  ld a,(SelShf)
  or a
  jr z,selClr
  ld a,(SelOn)
  or a
  ret nz
  ld (SelAnc),hl
  inc a
  ld (SelOn),a
  ret

; Drop the selection; its rows are drawn
; again. DE is kept.
;@ROUTINE clobbers A,carry,zero,sign,parity,halfCarry,HL

selClr:

  ld a,(SelOn)
  or a
  ret z
  xor a
  ld (SelOn),a
  push de
  ld hl,(SelLo)
  ld de,(SelHi)
  call selDmg
  pop de
  ret

; After a move: the selection's ends,
; and the rows between the old and the
; new cursor drawn again.
;@ROUTINE clobbers A,carry,zero,sign,parity,halfCarry,DE,HL

selAft:

  xor a
  ld (SelShf),a
  ld a,(SelOn)
  or a
  ret z
  ld hl,(SelAnc)
  ld de,(Cursor)
  call selOrd
  ld (SelLo),hl
  ld (SelHi),de
  ld hl,(SelOld)
  ld de,(Cursor)

; Offsets HL to DE, either order, join
; the range whose rows are drawn again.
;@ROUTINE in DE,HL clobbers A,carry,zero,sign,parity,halfCarry,DE,HL

selDmg:

  call selOrd
  ld a,(SelDp)
  or a
  jr z,.dm1
  push de
  ld de,(SelDlo)
  call selOrd    ; HL the lower
  pop de
  push hl
  ld hl,(SelDhi)
  call selOrd    ; DE the higher
  pop hl

; EditorSelectionDamageSet

.dm1:

  ld (SelDlo),hl
  ld (SelDhi),de
  ld a,1
  ld (SelDp),a
  ret

; HL the lower and DE the higher of the
; two.
;@ROUTINE in DE,HL out DE,HL clobbers A,carry,zero,sign,parity,halfCarry

selOrd:

  push hl
  rst $28
  pop hl
  ret c
  ex de,hl
  ret

; Delete the selection, the cursor at
; its start. NZ when it did. DE is kept.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,HL,IX

selDel:

  ld a,(SelOn)
  or a
  ret z
  push de
  ld hl,(SelHi)
  ld de,(SelLo)
  rst $28
  ex de,hl
  call bufDelRg
  pop de
  ret c          ; kept: Z and carry
  xor a
  ld (SelOn),a
  ld hl,(SelLo)
  ld (Cursor),hl
  call bufCha
  or 1           ; NZ, no carry
  ret

; Escape clears a selection or message.

selEsc:
  xor a
  ld (Status),a
  ld a,(SelOn)
  or a
  jp z,comRen
  call selClr
  or a
  jp comCom

; ^C: the selection to CLIP.TXT, then
; dropped. ^X: to CLIP.TXT, then
; deleted. With none, or failing, the
; bell.

selCpy:

  call selSave
  jp c,comUns
  call selClr
  or a
  jp comCom

; EditorSelectionCut

selCut:

  call selSave
  jp c,comUns
  call selDel
  or a
  jp comCom

; ^V: a selection is replaced by
; CLIP.TXT's text. No file, or no room,
; rings.

selPst:

  call selMode
  call selRea
  call selNorm
  jp comCom

; Return disk faults only for the
; clipboard. Restore TED's normal
; error policy before the next key.

selSave:
  call selMode
  call selWri

selNorm:
  push af
  ld e,0
  call selSet
  pop af
  ret

selMode:
  ld e,$FF

selSet:
  ld c,45
  jp callBdos

CbHad:    DB    0
CbPos:    DB    0
CbCr:     DB    0
%INCLUDE "clipio.asm"

; A file still backing document pieces
; must never be replaced by a copy.
; CY if the open name is reserved.

selOwn:
  ld a,(Fcb)
  or a
  jr nz,.drive
  ld c,25
  call callBdos
  inc a

.drive:
  ld hl,CbSys
  cp (hl)
  jr nz,.ok
  ld de,CbName
  ld c,3

.name:
  ld hl,Fcb+1
  ld b,11

.byte:
  ld a,(de)
  inc de
  xor (hl)
  inc hl
  and $7F
  jr nz,.skip
  djnz .byte
  scf
  ret

.rest:
  inc de

.skip:
  djnz .rest
  dec c
  jr nz,.name

.ok:
  or a
  ret

; Publish only after all source pages
; have been read. A CR LF is one end.

selWri:
  ld a,(SelOn)
  or a
  scf
  ret z
  call selOwn
  ret c
  call cbStart
  ret c
  ld hl,(SelLo)

.byte:
  ld de,(SelHi)
  rst $28
  jp z,cbFinish
  add hl,de
  rst $20
  jp c,cbAbort
  inc hl
  cp 13
  jr z,.byte
  cp 10
  jr nz,.put
  call cbEnd
  jr .next

.put:
  call cbPut

.next:
  jr nc,.byte
  jp cbAbort

; Stage in unused added-text space.
; Until the single splice succeeds,
; PdTop and all pieces stay unchanged.

selRea:
  call cbOpen
  ret c
  ld hl,(PdTop)
  ld de,PDADD0
  add hl,de
  ld (DocInp),hl

.read:
  push hl
  call cbGet
  pop hl
  jr c,.end
  cp 10
  jr nz,.put
  ld a,13
  call .put
  ret c
  ld a,10

.put:
  ld de,(TexLim)
  rst $28
  ccf
  ret c
  add hl,de
  ld (hl),a
  inc hl
  cp 13
  jr nz,.read
  or a
  ret

.end:
  or a
  scf
  ret nz
  ld de,(DocInp)
  rst $28
  ret z
  ld (DocIns),hl
  ld hl,(Cursor)
  ld de,0
  ld a,(SelOn)
  or a
  jr z,.splice
  ld hl,(SelHi)
  ld de,(SelLo)
  rst $28
  ex de,hl

.splice:
  ld (DocSta),hl
  ld (DocRem),de
  ld a,1
  call docStage
  ret c
  xor a
  ld (SelOn),a
  ld hl,(DocSta)
  ld de,(DocIns)
  add hl,de
  ld (Cursor),hl
  jp bufCha

; The selection in A's cell: bit 7 set
; when RenPoi is in it. C is used.
;@ROUTINE in A out A clobbers carry,zero,sign,parity,halfCarry,C,DE,HL

selAtt:

  ld c,a
  ld a,(SelOn)
  or a
  jr z,.at1
  ld hl,(RenPoi)
  call selIn
  jr nc,.at1
  ld a,c
  or $80
  ret

; EditorSelectionAttributeNone

.at1:

  ld a,c
  ret

; Carry when offset HL is selected.
;@ROUTINE in HL out carry clobbers A,zero,sign,parity,halfCarry,DE,HL

selIn:

  push hl
  ld de,(SelLo)
  or a
  sbc hl,de
  pop hl
  ccf
  ret nc         ; before it
  ld de,(SelHi)
  or a
  sbc hl,de
  ret

; A selected line end: a reversed space
; after the row's text.
;@ROUTINE clobbers A,carry,zero,sign,parity,halfCarry,BC,DE,HL

selEol:

  ld a,(SelOn)
  or a
  ret z
  ld hl,(LayRowEn)
  ld de,(Length)
  rst $28
  ret nc         ; the last line's end
  ld hl,(LayRowEn)
  call selIn
  ret nc
  ld a,$A0
  jp renCel

; After Prepare: the rows of the range
; to draw again. With no damage they are
; the damage, one row and the rest after
; it; otherwise they follow it. A and B
; are Prepare's, or the new ones.
;@ROUTINE in A,B out A,B clobbers carry,zero,sign,parity,halfCarry,C,DE,HL

selMrg:

  ld c,a
  ld a,(SelDp)
  or a
  ld a,c
  ret z
  xor a
  ld (SelDp),a
  ld a,c
  cp 3
  ret z          ; all rows anyway
  push bc
  ld hl,(SelDlo)
  call selRow
  ld (SelX1),a
  ld hl,(SelDhi)
  call selRow
  ld (SelX2),a
  pop bc
  ld a,1
  ld (SelXp),a
  ld a,c
  or a
  ret nz
  ld a,(SelX1)   ; no damage: its first
  ld b,a         ; row now, the rest
  inc a          ; after
  ld (SelX1),a
  ld a,1
  ret

; The row of offset HL, clamped to the
; rows shown.
;@ROUTINE in HL out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL

selRow:

  ex de,hl
  ld c,0
  ld a,(LayRowCo)
  ld b,a

; EditorSelectionRowLoop

.rw1:

  ld a,c
  inc a
  cp b
  jr nc,.rw2
  push de
  push bc
  call layBou1
  pop bc
  pop de
  rst $28
  jr z,.rw3
  jr nc,.rw2

; EditorSelectionRowNext

.rw3:

  inc c
  jr .rw1

; EditorSelectionRowDone

.rw2:

  ld a,c
  ret

; After the damage's rows, the range's:
; DisRow and DisEndRo set, NC. Carry
; when none is waiting.
;@ROUTINE out A,carry clobbers zero,sign,parity,halfCarry,B

selXtr:

  ld a,(SelXp)
  or a
  scf
  ret z
  xor a
  ld (SelXp),a
  ld a,(SelX2)
  ld b,a
  ld a,(SelX1)
  cp b
  jr z,.xt1
  ccf
  ret c          ; nothing after the
                 ; first

; EditorSelectionExtraSet

.xt1:

  ld (DisRow),a
  ld a,b
  inc a
  ld (DisEndRo),a
  or a
  ret
