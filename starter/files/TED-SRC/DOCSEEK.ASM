; TED pdoc routines from docSeek.

; Byte A from logical HL, below Length,
; in the span there and within DE
; bytes, DE nonzero: carry with HL the
; bytes before it, or no carry with HL
; the bytes searched. A failed read
; gives carry and HL 0, so the caller's
; match at HL meets the same failure
; there, as a match at every position
; would.
;@ROUTINE in A,DE,HL out HL,carry clobbers A,zero,sign,parity,halfCarry,BC,DE

docSeek:
  push af
  push de
  call docReaSp
  pop de
  jr c,.seeFa
  push hl
  ld h,d
  ld l,e
  sbc hl,bc
  pop hl
  jr nc,.seeAl   ; The span is within.
  ld b,d
  ld c,e

.seeAl:
  pop af
  or a           ; CPIR preserves carry.
  push hl
  ld d,b
  ld e,c
  cpir
  ex de,hl
  pop de         ; Span start.
  push af
  or a
  sbc hl,bc      ; Bytes inspected.
  push hl
  ld b,h
  ld c,l
  ex de,hl

; Count LFs while the page is here.
; The query byte cannot be an LF.

  ld de,(ScratchC)
  ld a,10

.lines:
  cpir
  jr nz,.done
  inc de
  jp pe,.lines

.done:
  ld (ScratchC),de
  pop hl
  pop af
  ret nz         ; CPIR kept NC.
  dec hl
  scf
  ret

.seeFa:
  pop af
  ld hl,0
  scf
  ret

; Exact literal match across spans. C
; nonzero (1..64), DE stable query bytes
; excluding newlines. Z=match, NZ=no
; match including EOF. C is preserved.
;@ROUTINE in HL,DE,C out A,carry,zero clobbers sign,parity,halfCarry,B,DE,HL
; EditorDocumentMatchLiteral

docMatLi:
  push bc

; EditorDocumentMatchSpan

.matSp:
  push hl        ; Logical start.
  push de        ; Query pointer.
  push bc        ; C still to match.
  call docReaSp
  ld a,c
  inc b
  dec b          ; Keep read carry.
  jr z,.short
  xor a          ; B=0 allows 256,
                 ; more than any query.

.short:
  pop bc
  pop de
  jr c,.matNo    ; EOF gives BC=0
                 ; from docReaSp, A=0.
  ld b,a
  push af        ; Length if exhausted.

; EditorDocumentMatchLoop

.matLo:
  ld a,(de)
  cp (hl)
  jr nz,.matYe   ; Keep NZ on failure.
  inc de
  inc hl
  dec c
  jr z,.matYe    ; Whole query matched.
  djnz .matLo
  pop af
  pop hl
  add a,l        ; Next logical start.
  ld l,a
  jr nc,.matSp
  inc h
  jr .matSp

; EditorDocumentMatchNo

.matNo:
  inc a          ; EOF is a mismatch.
  jr .exit

; EditorDocumentMatchYes

.matYe:
  pop hl         ; Discard span length.

.exit:
  pop hl
  pop bc
  ret

; Atomic validated splice using four
; request words: the checks, then the
; piece table changes.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL,IX
; EditorDocumentSplice

docSpl:
  xor a

; Only selRea enters with A=1. Its
; validated input is already at the
; unused end of the added text.

docStage:
  ld (PdStage),a
  xor a
  ld (DocChaFl),a
  ld hl,(DocSta)
  ld de,(Length)
  rst $28
  jr c,.staVa
  jp nz,docRanEr

; EditorDocumentStartValid

.staVa:
  ld hl,(DocSta)
  ld de,(DocRem)
  add hl,de
  jp c,docRanEr
  ld (DocEnd),hl
  ld de,(Length)
  rst $28
  jr c,.endVa
  jp nz,docRanEr

; EditorDocumentEndValid

.endVa:
  ld hl,(DocSta)
  call docCheEn
  ret c
  ld hl,(DocEnd)
  call docCheEn
  ret c
  ld hl,(Length)
  ld de,(DocRem)
  rst $28
  ld de,(DocIns)
  add hl,de
  jp c,docCapEr
  ld (DocNewLe),hl

; Room for the added bytes, and for two
; more pieces at most.

  ld hl,(PdTop)
  ld de,(DocIns)
  add hl,de
  jp c,docCapEr
  ld de,(TexCap)
  ex de,hl
  rst $28
  jp c,docCapEr
  ld hl,(PdNp)
  ld de,PDMAX-2
  rst $28
  jp nc,docCapEr
  ld a,1
  ld (DocWorFl),a
  ld bc,(DocIns)
  ld a,b
  or c
  jr z,.inpVa
  ld hl,(DocInp)
  ld a,(PdStage)
  or a
  call z,docCheEx
  ret c
  ld hl,(DocInp)
  ld d,0

; EditorDocumentValidateInput

.valIn:
  ld a,(hl)
  ld e,a
  ld a,d
  or a
  ld a,e
  jr z,.valOr
  cp 10
  jp nz,docTexEr
  ld d,0
  jr .valNe

; EditorDocumentValidateOrdinary

.valOr:
  cp 13
  jr nz,.valNo
  ld d,1
  jr .valNe

; EditorDocumentValidateNotCr

.valNo:
  cp 10
  jr z,.valNe
  cp 9
  jr z,.valn1
  cp 32
  jp c,docTexEr
  cp 127
  jp nc,docTexEr
  jr .valn1

; EditorDocumentValidateNewline

.valNe:
  ld a,3
  ld (DocWorFl),a

; EditorDocumentValidateNext

.valn1:
  inc hl
  dec bc
  ld a,b
  or c
  jr nz,.valIn
  ld a,d
  or a
  jp nz,docTexEr

; EditorDocumentInputValid

.inpVa:
  ld bc,(DocRem)
  ld hl,(DocIns)
  ld a,h
  or l
  or b
  or c
  ret z
  ld a,b
  or c
  jr z,.remSc
  ld (DocRanCo),bc
  ld hl,(DocSta)
  ld (DocRanOf),hl

; EditorDocumentRemovedSpan

.remSp:
  ld hl,(DocRanOf)
  call docReaSp
  jp c,docRanEr
  push hl
  ld hl,(DocRanCo)
  or a
  sbc hl,bc
  jr nc,.rems1
  ld bc,(DocRanCo)

; EditorDocumentRemovedSpanCount

.rems1:
  ld hl,(DocRanOf)
  add hl,bc
  ld (DocRanOf),hl
  ld hl,(DocRanCo)
  or a
  sbc hl,bc
  ld (DocRanCo),hl
  pop hl

; EditorDocumentScanRemoved

.scaRe:
  ld a,(hl)
  cp 10
  jr nz,.scar1
  ld a,3
  ld (DocWorFl),a
  jr .remSc

; EditorDocumentScanRemovedNext

.scar1:
  inc hl
  dec bc
  ld a,b
  or c
  jr nz,.scaRe
  ld hl,(DocRanCo)
  ld a,h
  or l
  jr nz,.remSp

; EditorDocumentRemovedScanned

.remSc:
  call pdEdit

; EditorDocumentPublish

docPub:
  ld hl,(DocNewLe)
  ld (Length),hl
  ld hl,(DocSta)
  ld (DocChaSt),hl
  ld hl,(DocRem)
  ld (DocChaRe),hl
  ld hl,(DocIns)
  ld (DocChaIn),hl
  ld a,(DocWorFl)
  ld (DocChaFl),a
  ld a,(DocPenCh)
  cp 2
  jr nc,.chaCo
  inc a
  ld (DocPenCh),a

; EditorDocumentChangeCountReady

.chaCo:
  xor a
  ret

; docAckCh clears the pending-change
; count after synchronous consumption.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry
; EditorDocumentAcknowledgeChanges

docAckCh:
  xor a
  ld (DocPenCh),a
  ret

; The accepted splice on the pieces: the
; removed range goes, then the inserted
; bytes join the added text and a piece
; names them. Every check has passed.

pdEdit:
  call pdReset
  ld hl,(DocRem)
  ld a,h
  or l
  jr nz,.remove
  ld hl,(DocSta)
  call pdSplit
  ld (PdA),hl
  jr .insert

.remove:
  ld hl,(DocEnd)
  call pdSplit
  ld (PdB),hl    ; First piece after.
  ld hl,(PdNp)
  ld (PdK),hl
  ld hl,(DocSta)
  call pdSplit   ; First piece removed.
  ld (PdA),hl

; A split at the start moves the end's
; piece up by one.

  ld hl,(PdNp)
  ld de,(PdK)
  rst $28
  ld de,(PdB)
  add hl,de
  ld de,(PdA)
  rst $28
  ld b,h
  ld c,l         ; Pieces to remove.
  ld hl,(PdA)
  call pdDel
  call pdReset

  ld hl,(DocIns)
  ld a,h
  or l
  ret z

; PdA still names the insertion point
; even when we removed the last piece.

.insert:

; The bytes go on the added text.

  ld hl,(PdTop)
  ld de,PDADD0
  add hl,de
  ex de,hl
  ld hl,(DocInp)
  ld bc,(DocIns)
  ld a,(PdStage)
  or a
  jr nz,.staged
  ldir

.staged:

; A piece of added text that ends where
; these begin grows instead.

  ld hl,(PdA)
  ld a,h
  or l
  jr z,.enew
  dec hl
  call pdEnt
  push hl
  pop ix
  ld a,(ix+0)
  or a
  jr z,.enew
  ld l,(ix+1)
  ld h,(ix+2)
  ld e,(ix+3)
  ld d,(ix+4)
  add hl,de
  ld de,(PdTop)
  rst $28
  jr nz,.enew
  ld l,(ix+3)
  ld h,(ix+4)
  ld de,(DocIns)
  add hl,de
  ld (ix+3),l
  ld (ix+4),h
  jr .edone

.enew:
  ld hl,(PdA)
  call pdOpens   ; Room at index PdA.
  ld hl,(PdA)
  call pdEnt
  ld (hl),1
  inc hl
  ld de,(PdTop)
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  ld de,(DocIns)
  ld (hl),e
  inc hl
  ld (hl),d

.edone:
  ld hl,(PdTop)
  ld de,(DocIns)
  add hl,de
  ld (PdTop),hl
  jp pdReset

; A piece boundary at logical HL, at
; most Length: HL the index of the piece
; that starts there, splitting one if
; need be.

pdSplit:
  ld (PdP),hl
  ld de,(Length)
  rst $28
  jr nz,.spl1
  ld hl,(PdNp)   ; The end.
  ret

.spl1:
  call pdFind
  jr nz,.spl2
  ld hl,(PdCi)   ; A piece starts here.
  ret

.spl2:
  ld (PdOff),hl
  ld hl,(PdCi)
  inc hl
  push hl
  call pdOpens   ; Room after it.
  ld hl,(PdCi)
  call pdEnt
  push hl
  pop ix         ; The piece cut short,
  ld de,5        ; then the rest.
  add hl,de
  ld a,(ix+0)
  ld (hl),a
  inc hl
  ld e,(ix+1)
  ld d,(ix+2)
  push hl
  ld hl,(PdOff)
  add hl,de
  ex de,hl
  pop hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  push hl
  ld l,(ix+3)
  ld h,(ix+4)
  ld de,(PdOff)
  rst $28
  ex de,hl
  pop hl
  ld (hl),e
  inc hl
  ld (hl),d
  ld hl,(PdOff)
  ld (ix+3),l
  ld (ix+4),h
  call pdReset
  pop hl
  ret

; Room for one piece at index HL: those
; from it on move up one.

pdOpens:
  push hl
  ld hl,(PdNp)
  call pdEnt
  dec hl         ; The last byte in use.
  pop de
  push hl
  ex de,hl
  call pdEnt     ; The first to move.
  ex de,hl
  pop hl
  push hl
  rst $28
  inc hl         ; Bytes to move.
  ld b,h
  ld c,l
  pop hl
  ld a,b
  or c
  jr z,.open1
  ld d,h
  ld e,l
  inc de
  inc de
  inc de
  inc de
  inc de
  lddr

.open1:
  ld hl,(PdNp)
  inc hl
  ld (PdNp),hl
  ret

; BC pieces from index HL go: those
; after them move down.

pdDel:
  ld a,b
  or c
  ret z
  ld (PdN),bc
  ld (PdK),hl
  add hl,bc
  push hl        ; The first kept.
  call pdEnt
  push hl        ; Its entry.
  ld hl,(PdK)
  call pdEnt
  ex de,hl       ; The first to go.
  pop hl
  pop bc
  push hl
  ld hl,(PdNp)
  or a
  sbc hl,bc      ; Pieces kept after.
  ld b,h
  ld c,l
  add hl,hl
  add hl,hl
  add hl,bc      ; Their bytes.
  ld b,h
  ld c,l
  pop hl
  ld a,b
  or c
  jr z,.del1
  ldir

.del1:
  ld hl,(PdNp)
  ld bc,(PdN)
  or a
  sbc hl,bc
  ld (PdNp),hl
  ret

; A legal cursor/range endpoint cannot
; follow the CR half of a CRLF pair.
;@ROUTINE in HL out A,carry,zero clobbers sign,parity,halfCarry,DE,HL
; EditorDocumentCheckEndpoint

docCheEn:
  ld a,h
  or l
  ret z
  dec hl
  rst $20
  cp 13
  jr z,docTexEr
  or a
  ret

; EditorDocumentRangeError

docRanEr:
  ld a,DOCERRRA
  scf
  ret

; EditorDocumentTextError

docTexEr:
  ld a,DOCERRTE
  scf
  ret

; EditorDocumentCapacityError

docCapEr:
  ld a,DOCERRCA
  scf
  ret

; EditorDocumentAliasError

docAliEr:
  ld a,DOCERRAL
  scf
  ret
