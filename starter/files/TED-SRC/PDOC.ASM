; The document, over a piece table. The
; original file stays on the card, read
; through a four-page cache; added text
; is kept in RAM. A piece is the kind,
; 0 for the file or 1 for added text,
; then its start and length. Saving
; writes the whole document, and the new
; file becomes the one piece.

; Offsets are logical and 16-bit, so a
; document holds at most 65,535 bytes.

; PDMAX, PDPAGE and PDSLOTS are in
; ted.asm, ahead of memory.asm. The
; added text starts at PDADD0, in
; ram.asm.

; Set the arena from TEXTBASE to HL: the
; piece table, the page slots, then the
; added text in the rest.
;@ROUTINE in HL out A clobbers carry,zero,sign,parity,halfCarry,DE,HL
; EditorDocumentSetLimit

docSetLi:
  ld (TexLim),hl
  ld de,PDADD0
  or a
  sbc hl,de
  ld (TexCap),hl
  ret

;@ROUTINE out A,HL,carry,zero clobbers sign,parity,halfCarry
; EditorDocumentReset

docRes:
  ld hl,0
  ld (Length),hl
  ld (PdNp),hl
  ld (PdTop),hl
  ld a,2
  ld (DocPenCh),a
  xor a
  ld (DocChaFl),a

; Nothing cached: no span, no piece
; cursor, no page.

pdForge:
  call pdReset
  ld hl,$FFFF
  ld (PdTag),hl
  ld (PdTag+2),hl
  ret

; Edits invalidate the saved span and
; piece cursor. The file pages survive.

pdReset:
  ld hl,0
  ld (PdLn),hl
  ld (PdCi),hl
  ld (PdCs),hl
  xor a
  ret

; Close the completed temporary file
; at HL and open it again for reading.
; Carry returns the save failure code.

pdSeal:
  push hl
  ex de,hl
  ld c,16
  call callBdos
  pop hl
  inc a
  jr nz,.closed
  ld a,STASAVCL
  scf
  ret

.closed:
  call pdPrep
  ret nc
  ld a,STASAVOP
  ret

; Open the file named at HL for random
; reads. Dma holds the new FCB until
; pdBind installs it. An empty document
; needs no backing file. On failure,
; return carry and ERRSTO with the live
; pieces and their FCB still intact.

pdPrep:
  ld de,(Length)
  ld a,d
  or e
  ret z
  ld de,Dma
  call buildFcb
  ld de,Dma
  ld c,15
  call callBdos
  inc a
  jr z,.bad
  or a
  ret

.bad:
  ld a,ERRSTO
  scf
  ret

; Use the file opened by pdPrep as the
; document's one piece. Save renames
; that file after opening it, so take
; the installed name from Fcb and the
; open extent from Dma.

pdBind:
  call pdForge
  ld hl,0
  ld (PdNp),hl
  ld (PdTop),hl
  ld hl,(Length)
  ld a,h
  or l
  ret z
  ld hl,Fcb
  ld de,PdFcb
  ld bc,12
  ldir
  ld hl,Dma+12
  ld bc,24
  ldir
  ld a,1
  ld (PdNp),a
  ld hl,TEXTBASE
  xor a
  ld (hl),a      ; From the file,
  inc hl
  ld (hl),a      ; at offset 0,
  inc hl
  ld (hl),a
  inc hl
  ld de,(Length)
  ld (hl),e      ; the whole length.
  inc hl
  ld (hl),d
  ret

; docReaBy reads the byte at logical HL.
; On success, A holds the byte. EOF or a
; range error sets carry. HL and BC
; survive.
;@ROUTINE in HL out A,carry,zero clobbers sign,parity,halfCarry,DE
; EditorDocumentReadByte

; RST 4 saves HL and loads DE with
; PdLs. A hit is inside a live piece,
; so only a miss needs the EOF test.

docReaBy:
  or a
  sbc hl,de      ; Offset in the span.
  jr c,.miss
  ex de,hl
  ld hl,(PdLn)
  scf
  sbc hl,de      ; Length > offset?
  jr c,.miss
  ld hl,(PdLp)
  add hl,de

.reab1:
  ld a,(hl)
  pop hl
  or a
  ret

.miss:
  pop hl         ; Restore the offset.
  push hl
  push bc
  call pdSlow
  pop bc
  jr nc,.reab1
  pop hl
  ret

; Forward span at logical HL: its first
; byte's address in HL and a nonzero
; count in BC. EOF or range gives BC=0
; and carry. A span ends at a piece's
; or a page's end.
;@ROUTINE in HL out A,HL,BC,carry,zero clobbers sign,parity,halfCarry,DE
; EditorDocumentReadSpan

docReaSp:
  call pdSpan
  jr c,.reas3
  xor a
  ret

; EditorDocumentReadSpanEnd

.reas3:
  ld bc,0
  scf
  ret

; The span at logical HL:
; HL its address, BC its count. The
; last span found is kept, so reading
; on through it costs no search. Carry
; for a read that failed.

pdSpan:
  push hl
  ld de,(PdLs)
  or a
  sbc hl,de      ; Into the kept span.
  jr c,.smiss
  ld b,h
  ld c,l
  ld hl,(PdLn)
  or a
  sbc hl,bc      ; Bytes left in it.
  jr c,.smiss
  jr z,.smiss
  push hl
  ld hl,(PdLp)
  add hl,bc
  pop bc
  pop de
  or a
  ret

.smiss:
  pop hl

; Find the piece, then its bytes. IX is
; the caller's again after.

pdSlow:
  ld de,(Length)
  rst $28
  ccf
  ret c          ; At or beyond EOF.
  add hl,de
  push ix
  call pdSlo1
  pop ix
  ret

pdSlo1:
  ld (PdP),hl
  call pdFind
  ld b,h
  ld c,l         ; BC within piece.
  ld a,(ix+0)
  or a
  jr z,.sfile

; Added text: the whole piece is one
; span in RAM.

  ld l,(ix+1)
  ld h,(ix+2)
  ld de,PDADD0
  add hl,de
  ld (PdLp),hl
  ld hl,(PdCs)
  ld (PdLs),hl
  ld l,(ix+3)
  ld h,(ix+4)
  jr .keep

; From the file: the part of the piece
; within one page.

.sfile:
  ld l,(ix+1)
  ld h,(ix+2)
  add hl,bc      ; File offset.
  push bc        ; Offset in piece.
  push hl
  ld a,h
  srl a          ; Its page: offset/512.
  call pdLoad
  pop de
  pop bc
  ret c
  ld a,d
  and 1
  ld d,a         ; DE within page.
  add hl,de
  push bc        ; Offset in piece.
  push de        ; Offset in page.
  push hl        ; Address of byte P.

; Keep bytes on both sides of P.
; Prefix BC is the smaller offset,
; back to the piece or page start.

  ld h,b
  ld l,c
  rst $28
  jr nc,.page
  add hl,de
  ex de,hl       ; Piece starts later.

.page:
  ld b,d
  ld c,e
  pop hl
  rst $28
  ld (PdLp),hl
  ld hl,(PdP)
  rst $28
  ld (PdLs),hl

; Count forward up to either end.
; Add BC to include the prefix.

  pop de
  ld hl,PDPAGE
  rst $28
  pop de
  push hl
  ld l,(ix+3)
  ld h,(ix+4)
  rst $28
  pop de
  push hl
  rst $28
  pop hl
  jr c,.piece
  ex de,hl

.piece:
  add hl,bc

.keep:
  ld (PdLn),hl
  or a
  sbc hl,bc
  push hl
  ld hl,(PdLp)
  add hl,bc
  pop bc
  or a
  ret

; Page A of the file into a slot: HL its
; address, carry for a failed read. Four
; records fill one slot. A miss takes
; the next slot in round-robin order.

pdLoad:
  ld (PdPg),a
  ld hl,PdTag
  ld b,0

.load1:
  ld a,(PdPg)
  cp (hl)
  jp z,.loadh    ; Already there.
  inc hl
  inc b
  ld a,b
  cp PDSLOTS
  jr nz,.load1
  ld a,(PdNext)
  ld b,a
  inc a
  and PDSLOTS-1
  ld (PdNext),a
  ld e,b
  ld d,0
  ld hl,PdTag
  add hl,de
  ld (hl),$FF    ; Unknown while read.
  push hl
  push bc
  call pdSlot
  ld (PdT),hl
  ld a,(PdPg)
  ld l,a
  ld h,0
  add hl,hl
  add hl,hl      ; Its first record.
  ld (PdFcb+33),hl
  xor a
  ld (PdFcb+35),a
  ld b,4

.read:
  push bc
  ld de,(PdT)
  call setDma
  ld de,PdFcb
  ld c,33
  call callBdos
  pop bc
  cp 2
  jr nc,.rbad    ; 1 is past the file's
                 ; end: a page's tail.
  ld hl,(PdT)
  ld de,128
  add hl,de
  ld (PdT),hl
  ld hl,(PdFcb+33)
  inc hl
  ld (PdFcb+33),hl
  djnz .read
  ld de,Dma      ; TED's own Dma again.
  call setDma
  pop bc
  pop hl
  ld a,(PdPg)
  ld (hl),a
  call pdSlot
  or a
  ret

.rbad:
  ld de,Dma
  call setDma
  pop bc
  pop hl
  xor a          ; No span kept.
  ld (PdLn),a
  ld (PdLn+1),a
  inc a          ; Discard search count.
  ld (LitNew),a
  scf
  ret

.loadh:
  call pdSlot
  or a
  ret

; The address of slot B.

pdSlot:
  ld hl,PDTAB0
  ld a,b
  add a,a        ; 512 bytes: B*2 to
  add a,h        ; the high byte.
  ld h,a
  ret

; Both callers have checked PdP is
; below Length. The pieces cover that
; range. Return IX at the entry and
; HL at the offset within it. Keep
; the index and logical start for
; forward scans until the next edit.

pdFind:
  ld hl,(PdP)
  ld de,(PdCs)
  rst $28
  jr c,.first
  push hl
  ld hl,(PdCi)
  ld b,h
  ld c,l
  call pdEnt
  push hl
  pop ix
  pop hl
  jr .walk

.first:
  add hl,de      ; Before cached piece.
  ld bc,0
  ld ix,TEXTBASE

.walk:
  ld e,(ix+3)
  ld d,(ix+4)
  rst $28
  jr c,.hit
  inc bc
  ld de,5
  add ix,de
  jr .walk

.hit:
  add hl,de      ; Offset in piece.
  ld (PdCi),bc
  ex de,hl
  ld hl,(PdP)
  rst $28
  ld (PdCs),hl
  ex de,hl
  ld a,h
  or l           ; Z at a boundary.
  ret

; HL = the entry of piece HL.

pdEnt:
  ld d,h
  ld e,l
  add hl,hl
  add hl,hl
  add hl,de
  ld de,TEXTBASE
  add hl,de
  ret

; Checked logical copy to external DE,
; BC bytes. Zero length at EOF is valid.
; Destination must not overlap the arena
; or document scratch. All bounds are
; checked before the first destination
; write. Spans are consumed in bulk.
;@ROUTINE in HL,DE,BC out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorDocumentReadRange

docReaRa:
  ld (DocRanOf),hl
  ld (DocRanTa),de
  ld (DocRanCo),bc
  add hl,bc
  jp c,docRanEr
  ld de,(Length)
  rst $28
  jr c,.ranVa
  jp nz,docRanEr

; EditorDocumentRangeValid

.ranVa:
  ld a,b
  or c
  ret z
  ld hl,(DocRanTa)
  call docCheEx
  ret c

; EditorDocumentReadRangeLoop

.rear1:
  ld hl,(DocRanOf)
  call docReaSp
  jp c,docRanEr
  ld de,(DocRanCo)
  push hl
  ld h,b
  ld l,c
  rst $28
  jr c,.rear2
  ld b,d
  ld c,e

; EditorDocumentReadRangeSpan

.rear2:
  pop hl
  push bc
  ld de,(DocRanTa)
  ldir
  ld (DocRanTa),de
  pop bc
  ld hl,(DocRanOf)
  add hl,bc
  ld (DocRanOf),hl
  ld hl,(DocRanCo)
  or a
  sbc hl,bc
  ld (DocRanCo),hl
  ld a,h
  or l
  jr nz,.rear1
  ret

; HL pointer, BC nonzero count. Reject
; wrapped spans and overlap with the
; arena or any document
; request/result/scratch byte before
; reading/writing.
;@ROUTINE in HL,BC out A,carry,zero clobbers sign,parity,halfCarry,DE,HL
; EditorDocumentCheckExternal

docCheEx:
  push hl
  add hl,bc
  jr c,.extWr
  ld de,Length
  rst $28
  pop hl
  jr c,.extAr
  jr z,.extAr
  push hl
  ld de,Length+2
  rst $28
  pop hl
  jp c,docAliEr

; EditorDocumentExternalArena

.extAr:
  push hl
  add hl,bc
  jr c,.extWr
  ld de,TEXTBASE
  rst $28
  pop hl
  jr c,.extWo
  jr z,.extWo
  push hl
  ld de,(TexLim)
  rst $28
  pop hl
  jp c,docAliEr

; EditorDocumentExternalWorkspace

.extWo:
  push hl
  add hl,bc
  ld de,DocSta
  rst $28
  pop hl
  jr c,.extRe
  jr z,.extRe
  ld de,DocWorEn
  rst $28
  jp c,docAliEr

; EditorDocumentExternalReady

.extRe:
  xor a
  ret

; EditorDocumentExternalWrap

.extWr:
  pop hl
  jp docRanEr
