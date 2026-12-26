; TAS sym routines from patch.

; patch fills the field of the pending
; reference at IX from the symbol's
; value plus the addend, with each field
; kind's own range check. A failure is
; reported at the reference, not at
; the definition.

patch:
  push hl        ; Field address.

; Sign-extend the addend into DE.
; D supplies the sign byte for the
; upper two bytes of the 24-bit sum.

  ld a,(ix+PADD)
  ld e,a         ; E is the addend's low
                 ; byte.
  rlca
  sbc a,a
  ld d,a         ; D is its sign, for
                 ; both upper bytes.
  ld hl,(DEFV)   ; Add it to the
                 ; symbol's value: C:HL.
  add hl,de      ; Carry into the top
                 ; byte of the sum.
  ld a,(DEFX)
  adc a,d        ; Top byte, with carry.
  pop de         ; Field in memory.
  ld c,a
  or a           ; The sum must stay in
                 ; the word's range.
  jr z,.ok       ; A top byte of 0 is in
                 ; range.
  inc a          ; Only FFh is a legal
                 ; top byte otherwise.
  jr nz,.range
  bit 7,h        ; Then bit 15 must be
                 ; set.
  jr z,.range

.ok:

; The field's kind, tested by DEC A.

  ld a,(ix+PKIND)
  and $7F        ; Less the short mark.
  dec a          ; After four, A is 1 to
                 ; 3 for kinds 5 to 7.
  jr z,.byte     ; Kind 1: a
                 ; range-checked byte.
  dec a
  jr z,.word     ; Kind 2: a word.
  dec a
  jr z,.rel      ; Kind 3: relative.
  dec a
  jr z,.disp     ; Kind 4: an index
                 ; displacement.
  cp 3           ; Kind 7 is HIGH.
  jr z,.high
  ld a,l         ; Kinds 5 and 6 take
                 ; the low byte.

.put:
  ld (de),a      ; The field gets its
                 ; one byte.

.mark:
  ld a,(DEFK)    ; Now a driver may need
                 ; a mark for this
                 ; field.
  ld b,a         ; The value's kind and
                 ; the field's kind.
  ld a,(ix+PKIND)
  and $7F        ; Less the short mark.
  ld c,a
  jp markF       ; markF does nothing
                 ; unless in a driver.

.byte:
  ld a,h         ; Kind 1 must fit a
                 ; byte exactly.
  or c
  jr nz,.range   ; Above 255 or
                 ; negative: refused.
  ld a,l
  jr .put

.word:
  ld a,l
  ld (de),a      ; Words are
                 ; little-endian in the
                 ; image.
  inc de
  ld a,h
  ld (de),a
  dec de         ; DE back at the field
                 ; for the mark.
  jr .mark

.high:
  ld a,h         ; Bits 8 to 15.
  jr .put

.disp:
  ld a,l         ; Kind 4 is a signed
                 ; byte, all 24 bits of
                 ; it.
  rlca
  sbc a,a
  cp h
  jr nz,.range   ; The middle byte must
                 ; be the sign.
  cp c
  jr nz,.range   ; The top byte too.
  ld a,l
  jr .put

.rel:
  push de        ; Kind 3 counts from
                 ; the byte after the
                 ; field.
  push hl        ; The field and value
                 ; wait.
  ld hl,(DELTA)  ; The field's memory
                 ; less DELTA is its
                 ; address.
  ex de,hl
  or a           ; HL holds the field's
                 ; address.
  sbc hl,de
  inc hl         ; One past the field.
  ex de,hl
  pop hl
  or a
  sbc hl,de      ; Distance from the end
                 ; of the field.
  pop de
  ld a,l         ; The distance must be
                 ; a signed byte.
  rlca
  sbc a,a
  cp h
  ld a,l         ; Keeps Z of the
                 ; compare.
  jr z,.put
  call atPlace   ; Out of range: report
                 ; at the reference.
  jp erFar

.range:
  call atPlace   ; Out of range: report
                 ; at the reference.
  jp erRng

; atPlace points the error report at the
; pending reference IX: its file, line
; and column. LINEP goes to 0 so that
; ERRP is the column by itself.

atPlace:
  bit 7,(ix+PKIND)
  ret nz         ; A short entry: the
                 ; definition's place.
  push ix
  pop hl
  ld de,PFILE
  add hl,de
  ld de,CURNAME
  ld bc,PCOL-PFILE
  ldir           ; Restore file and line.
  ld l,(hl)      ; PCOL follows them.
  ld h,b         ; BC is zero.
  dec hl         ; And this column:
                 ; error counts from
                 ; one.
  ld (ERRP),hl
  ld hl,0
  ld (LINEP),hl  ; LINEP of 0 means ERRP
                 ; is the column alone.
  ret

; pendV queues a field on a symbol.
; Takes A the field's kind, DE the
; field, HL the symbol, C the addend, B
; the column. The current file and line
; are stored too, so that an error at
; the patch can name this reference.

pendV:
  push hl
  push bc
  push de
  push af
  cp FK_WORD     ; A word, and the chain
  jr nz,.full    ; started: no place.
  inc hl
  inc hl
  ld a,(hl)      ; The chain's head.
  inc hl
  or (hl)
  jr z,.full     ; The first keeps its
                 ; place for errors.
  ld hl,PFREES   ; A short block, from
  ld bc,PSHORT   ; its own free list.
  ld a,PKSHORT   ; Marked short.
  jr .make

.full:
  ld hl,PFREE    ; All the parts wait on
                 ; the stack for the
                 ; block.
  ld bc,PENDSZ
  xor a          ; No mark.

.make:
  push af        ; The mark.
  call allocF    ; A block from the free
                 ; list, or the heap.
  push hl
  pop iy         ; IY keeps the block.
  inc hl
  inc hl         ; HL at PADDR.
  pop bc         ; B is the mark.
  pop af         ; A is the field's kind.
  or b           ; With the mark.
  pop de
  ld (hl),e      ; PADDR.
  inc hl
  ld (hl),d
  inc hl
  ld (hl),a      ; PKIND.
  inc hl
  pop bc
  ld (hl),c      ; PADD.
  rlca           ; The mark, in carry.
  jr c,.link     ; Short: no more.
  inc hl
  ld a,b         ; Keep the column over
  ex de,hl       ; the file and line.
  ld hl,CURNAME
  ld bc,PCOL-PFILE
  ldir
  ld (de),a      ; PCOL.

.link:
  pop hl         ; The symbol: its value
                 ; word heads the chain.
  inc hl
  inc hl
  push iy        ; The new entry becomes
                 ; the head.
  pop de
  jp linkHead

; closeSc closes the private scope at a
; global label. A private still
; undefined is an error here. All the
; scope's blocks go to the
; free pool.

closeSc:
  call privUnd   ; Any undefined in this
                 ; scope?
  jp nc,erPriv
  call tsScope   ; Its privates go to
                 ; the spool.
  ld hl,(PRIVH)
  ld a,h         ; An empty scope has
                 ; nothing to free.
  or l
  ret z
  ld de,(VFREE)  ; The whole list joins
                 ; the free list.
  ld hl,(PRIVT)  ; The scope's first
                 ; block is the list's
                 ; tail.
  ld (hl),e
  inc hl         ; The tail's next is
                 ; the old free list.
  ld (hl),d
  ld hl,(PRIVH)
  ld (VFREE),hl  ; The scope's head
                 ; heads the free list.
  ld hl,0
  ld (PRIVH),hl  ; The scope is empty
                 ; now.
  ret

; privUnd looks for an undefined name in
; the private scope. NC with HL at the
; newest one, or carry if there is none.

privUnd:
  ld hl,PRIVH

.next:
  call nextHL
  scf
  ret z
  call recFlag
  add a,a        ; Bit 7, defined, goes
                 ; to carry.
  jr c,.next
  ret

; nextHL follows a link word at HL into
; HL and sets Z when it is zero.

nextHL:
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  or h
  ret

; finish runs at the root file's end.
; Anything still undefined is an error
; at its first reference, the earliest
; symbol first;
; otherwise the output is written.

finish:
  call privUnd   ; Any private undefined
                 ; at the end?
  jr nc,erUndef  ; Report it at its
                 ; first reference.
  ld hl,0        ; No undefined record
                 ; found yet.

; BUCKET now holds the
; highest undefined.

  ld (BUCKET),hl
  ld hl,HASHT

; One count per bucket.

  ld b,HASHMSK+1

.bucket:
  push bc
  push hl        ; The bucket's address
                 ; is kept for the next.

.walk:
  call nextHL
  jr z,.nextb    ; End of this bucket's
                 ; chain.
  call recFlag
  bit 7,a
  jr nz,.walk    ; Skip defined records.
  ex de,hl       ; Is this one above the
                 ; best so far?
  ld hl,(BUCKET)
  or a
  sbc hl,de
  ex de,hl       ; The record back in
                 ; HL.
  jr nc,.walk    ; Not above the best:
                 ; next.

; Above: this is now the best.

  ld (BUCKET),hl
  jr .walk

.nextb:
  pop hl
  inc hl         ; Next bucket, a word
                 ; further.
  inc hl
  pop bc
  djnz .bucket   ; On through every
                 ; bucket.
  ld hl,(BUCKET)
  ld a,h
  or l
  jp z,seal      ; No undefined symbol:
                 ; the output is next.

; erUndef reports the undefined symbol
; at HL, at its first reference: chains
; grow at the head, so that is the
; chain's last entry.

erUndef:
  ld (UNDEFR),hl
  inc hl
  inc hl
  call nextHL    ; First link.

.tail:
  push hl        ; Keep the entry that
  call nextHL    ; owns the link.
  jr z,.last
  pop de
  jr .tail

.last:
  pop ix
  call atPlace   ; Point errors at that
                 ; first reference.
  jp erUnd
