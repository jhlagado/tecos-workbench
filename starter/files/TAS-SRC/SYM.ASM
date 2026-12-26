; Symbols. A hash index leads to records
; in the heap, which comes down from the
; top of the TPA. A global record has
; enough name storage for its actual
; length. A private record uses a
; fixed-size pool block that is reused
; after the private scope closes.
; An undefined symbol's value
; word heads a chain of
; pending references.

; allocF takes a block from the free
; list whose head is at HL, or from the
; heap if the list is empty. Takes BC
; the block's size for that case.
; Returns HL.

allocF:
  ld e,(hl)      ; DE is the list's
                 ; head.
  inc hl
  ld d,(hl)
  ld a,d         ; Zero head: the list
                 ; is empty.
  or e
  jr z,alloc     ; An empty list falls
                 ; through to the heap.
  ld a,(de)      ; The first block's
                 ; link: its low byte.
  dec hl         ; Its link becomes the
                 ; list's head.
  ld (hl),a      ; HL points back at the
                 ; head's low byte.
  inc de
  ld a,(de)
  inc hl
  ld (hl),a      ; The head word is
                 ; rewritten in two
                 ; steps.
  dec de
  ex de,hl       ; The block is returned
                 ; in HL.
  ret

; alloc takes BC bytes from the heap.
; Returns HL at them. A heap that
; reaches the image goes to the window's
; hook, which keeps HL.

alloc:

; The heap's low end moves down by BC.

  ld hl,(HEAPLO)
  or a
  sbc hl,bc

; The new low end is the block itself.

  ld (HEAPLO),hl
  ld a,(PTR+1)   ; The image's page plus
                 ; one.
  inc a          ; roomQ holds the rest
                 ; back.
  cp h
  jp nc,slide    ; The window's hook
                 ; keeps HL, so alloc
                 ; returns.
  ret

; lookup finds the name in NAMBUF, in
; the private list if PRIVF says so,
; else through the hash index, and makes
; a record if it is new. Returns HL at
; the record and A its flags.

lookup:
  ld a,(PRIVF)   ; A private name uses
                 ; its own list.
  or a
  jr nz,lookP
  ld a,(HASHV)   ; The hash picks the
                 ; bucket.
  and HASHMSK    ; HASHMSK leaves a
                 ; bucket's number.
  add a,a
  ld l,a

; A bucket is a word in a
; page-aligned table.

  ld h,HIGH(HASHT)

; Kept in case the record must be made.

  ld (BUCKET),hl

.walk:
  call nextHL    ; Follow the link.
  jr z,.new
  call nameEq    ; Z: this record is the
                 ; name.
  jr nz,.walk
  jp recFlag     ; Return the record's
                 ; flags in A.

.new:
  ld a,(NAMLEN)  ; A record is the fixed
                 ; part and the name.
  add a,RNAME
  ld b,0         ; B is 0: BC is the
                 ; record's size.
  ld c,a
  call alloc
  ld c,0         ; Global flags.
  ex de,hl       ; The new record goes
                 ; at the bucket's head.
  ld hl,(BUCKET)
  call linkHead
  jr recFill

; linkHead inserts node DE at the head
; of the list whose head word is at HL.
; Returns HL = DE. Keeps BC.

linkHead:
  ld a,(hl)
  ld (de),a
  ld (hl),e
  inc hl
  ld a,(hl)
  ld (hl),d
  inc de
  ld (de),a
  dec de
  ex de,hl
  ret

; lookP does lookup's work for a private
; name: a list walked in full, since a
; scope holds few names. A private name
; before any global label is an error.

lookP:
  ld a,(SCOPE)
  or a
  jp z,erScop    ; No global label yet:
                 ; refused.
  ld hl,(PRIVH)  ; HL walks the scope's
                 ; private list.

.walk:
  ld a,h
  or l           ; A zero link ends the
                 ; list.
  jr z,.new
  call nameEq    ; Compares the whole
                 ; name.
  jr z,recFlag
  call nextHL    ; On to the next
  jr nz,.walk    ; private record.

.new:
  ld hl,VFREE
  ld bc,PRIVSZ   ; Blocks have room for
                 ; the longest name.
  call allocF
  ld c,FLPRIV    ; Private flags.
  ld de,(PRIVH)
  ld (hl),e      ; This block's next is
                 ; the old head.
  inc hl
  ld (hl),d
  dec hl
  ld a,d         ; Was the list empty?
  or e           ; The first in a scope
                 ; stays the tail.
  jr nz,.link
  ld (PRIVT),hl

.link:
  ld (PRIVH),hl  ; This block is the new
                 ; head.

; recFill sets flags C, an empty chain
; and the name from NAMBUF in record HL.
; Returns the flags in A.

recFill:
  push hl
  inc hl
  inc hl         ; HL at the value word.
  xor a          ; The value word starts
                 ; at zero: no pending.
  ld (hl),a
  inc hl
  ld (hl),a
  inc hl
  ld (hl),c      ; Bit 7 clear:
                 ; undefined.
  pop hl
  push hl
  call recNum    ; Its number and case.
  ld de,RNAME
  add hl,de
  ex de,hl
  ld hl,NAMBUF   ; The name is stored as
                 ; it stands in NAMBUF.
  ld a,(NAMLEN)
  ld c,a
  ld b,0
  ldir
  ex de,hl       ; HL one past the name.
  dec hl
  set 7,(hl)     ; The last character
                 ; carries the end bit.
  pop hl         ; The record, back in
                 ; HL.

; recFlag returns A, the flags of the
; record at HL. Keeps HL.

recFlag:
  push hl        ; HL must come back
                 ; unchanged.
  ld de,RFLAG
  add hl,de      ; The flags sit at a
                 ; fixed offset.
  ld a,(hl)
  pop hl         ; HL is unchanged for
                 ; the caller.
  ret

; nameLen returns the length of the name
; in the record at HL. B receives the
; count. Changes A, DE and flags.

nameLen:
  push hl
  ld de,RNAME
  add hl,de      ; HL at the first
                 ; character.
  ld b,0

.count:
  inc b
  ld a,(hl)
  inc hl
  add a,a        ; Bit 7, the end bit,
                 ; goes to carry.
  jr nc,.count
  pop hl
  ret

; nameEq compares the record at HL with
; NAMBUF: Z if the same. Each character
; is compared, and the record's name
; must end where NAMBUF's does. NAMBUF
; lies within one page. Keeps HL.

nameEq:
  push hl
  ld de,RNAME
  add hl,de      ; HL at the name in the
                 ; record.
  ex de,hl
  ld hl,NAMBUF
  ld a,(NAMLEN)
  ld b,a
  call nameCmp
  pop hl
  ret

; In a table, advance DE past the word
; even on a mismatch. Keep C and Z.

tabMatch:
  call nameCmp
  jr z,.hit

.skip:
  ld a,(de)
  inc de
  rlca
  jr nc,.skip
  or 1
  ret

.hit:
  inc de
  ret

; Compare B bytes at HL in NAMBUF
; with a high-bit terminated name at
; DE. Z for an exact match. Leave DE
; on the last byte or first mismatch.

nameCmp:
  ld a,(de)
  xor (hl)
  jr nz,.diff
  inc de
  inc l
  djnz nameCmp
  inc a          ; Table word longer.
  ret

.diff:
  cp $80
  ret nz
  dec b          ; Both names end here?
  ret

; define gives the record at HL the
; value DE, top byte C, and patches
; every field waiting on it. B is the
; kind, with bit 7 set for a label.
; Defining a name twice is an error.

define:
  ld (DEFV),de   ; patch reads these for
                 ; every pending entry.
  ld a,c
  ld (DEFX),a
  ld a,b
  and 3          ; Bit 7 of B is not the
                 ; kind: it marks a
                 ; label.
  ld (DEFK),a
  ld de,RFLAG    ; HL moves to the
                 ; flags.
  add hl,de
  ld a,(hl)      ; The flags are one
                 ; byte past the value
                 ; word.
  bit 7,a
  jp nz,erDup    ; A symbol has one
                 ; definition.
; From here bit 3 will mean a label.

  and ~FLPRIV&255
  or FLDEF       ; Defined, from now on.
  inc c          ; A nonzero top byte
                 ; means a negative
                 ; value.
  dec c          ; C is 0 or FFh, the
                 ; value's top byte.
  jr z,.pos
  or FLNEG

.pos:
  bit 7,b        ; doLabel sets this; an
                 ; equate does not.
  jr z,.equ
  or FLPRIV

.equ:
  ld e,a
  ld a,(DEFK)    ; The kind goes in bits
                 ; 4-5.
  rlca
  rlca           ; Four rotates put the
                 ; kind in bits 4-5.
  rlca
  rlca
  or e           ; The new flags are
                 ; written once.
  ld (hl),a
  dec hl         ; The value word holds
                 ; the pending chain.
  ld b,(hl)      ; B takes the chain as
                 ; the value goes in.
  ld a,(DEFV+1)
  ld (hl),a
  dec hl
  ld c,(hl)      ; The value word holds
                 ; the chain's low byte.
  ld a,(DEFV)
  ld (hl),a

.chain:
  ld a,b         ; BC walks the chain of
                 ; pending references.
  or c
  ret z          ; End of the chain: all
                 ; fields are patched.
  push bc
  pop ix         ; IX addresses the
                 ; pending entry.
  call patchH    ; The window's hook
                 ; finds the field
                 ; first.
  push ix
  pop hl
  ld e,l         ; DE keeps the entry
  ld d,h         ; for the free list.
  ld c,(hl)
  inc hl
  ld b,(hl)
  ld hl,PFREE    ; The block goes back
                 ; on its free list.
  bit 7,(ix+PKIND)
  jr z,.free
  ld hl,PFREES   ; A short one's own.

.free:
  call linkHead
  jr .chain
