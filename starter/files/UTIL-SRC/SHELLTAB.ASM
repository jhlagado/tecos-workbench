; SHELL.COM's DIR table: each name's
; largest end record. Included by
; shell.asm.

; Private transient header, bucket heads
; and nodes. Each node has key[11],
; max[3], next[2]. DNEXT is the next
; free node: DNODE plus 16 times the
; names.
; The table lies in the TPA, which a
; service never takes below 7A00h, and
; holds 512 names, as many entries as a
; directory has, so it never fills.

DNEXT  EQU DBASE+2
DKEY   EQU DBASE+4
DCAND  EQU DKEY+11
DHASH  EQU DCAND+3
DLINK  EQU DHASH+1
DHEAD  EQU DBASE+64
DNODE  EQU DHEAD+256

; HL is an entry/FCB, before its eleven
; name bytes. Write DKEY and DHASH, with
; attributes masked and the HMAP's
; rotate/XOR hash. Return HL at EX.
; Changes AF, BC and DE.

DAGKEY:
  inc hl         ; past user/drive byte
  ld de,DKEY     ; masked full identity
  ld b,11        ; all eight plus three
  xor a          ; same HMAP hash seed

DAK1:
  rlca           ; the hash's rotation
  ld c,a         ; hash across masking
  ld a,(hl)
  and $7F        ; attributes share keys
  ld (de),a
  xor c          ; hash is not identity
  inc hl
  inc de
  djnz DAK1      ; HL ends at EX
  ld (DHASH),a   ; bucket uses low seven
  ret

; HL is at EX. Write DCAND as unsigned
; 24-bit ((S2&63)*32+(EX&31))*128+RC. S1
; is ignored; RC is not clamped. Return
; HL at RC; changes AF, BC and DE.

DAGREC:
  ld a,(hl)
  and $1F        ; ignore reserved EX
  ld d,a
  ld e,0         ; EX bit 0 goes here
  srl d          ; EX bits 1..4
  rr e           ; EX bit 0 at bit 7
  inc hl
  inc hl
  ld a,(hl)
  and $3F        ; logical S2 bits
  rlca
  rlca
  rlca
  rlca
  ld c,a         ; swapped S2 nibbles
  and $F0        ; S2 low four in middle
  or d           ; disjoint EX bits
  ld d,a
  ld a,c
  and 3          ; S2 high two
  ld b,a         ; third record byte
  inc hl
  ld a,(hl)
  add a,e        ; unsigned RC, no clamp
  ld e,a
  jr nc,DAR1     ; no low-byte carry
  inc d          ; carry into middle
  jr nz,DAR1     ; middle did not wrap
  inc b          ; carry into high byte

DAR1:
  ld (DCAND),de  ; low and middle
  ld a,b         ; high byte, with
                 ; any RC carry
  ld (DCAND+2),a
  ret

; Look up DKEY/DHASH. NC: HL points at
; its maximum. C: DLINK is the empty
; head/next word for insertion. Changes
; AF, BC and DE.

DAGFIND:
  ld a,(DHASH)
  and $7F        ; 128 two-byte heads
  ld l,a
  ld h,0         ; unsigned hash index
  add hl,hl      ; word-sized heads
  ld de,DHEAD    ; head, not node
  add hl,de

DAF1:
  ld (DLINK),hl  ; empty link for insert
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld a,d
  or e           ; a null link
  scf            ; missing
  ret z          ; DLINK is still empty
  ex de,hl       ; linked node address
  push hl        ; base if key differs
  ld de,DKEY
  ld b,11        ; hash is not identity

DAF2:
  ld a,(de)
  cp (hl)        ; all masked key bytes
  jr nz,DAF3     ; next in same bucket
  inc de
  inc hl         ; ends at maximum low
  djnz DAF2
  pop de         ; discard saved base
  ret            ; matched: Z and NC

DAF3:
  pop hl         ; back to node base
  ld de,14       ; its next-link word
  add hl,de
  jr DAF1

; Maximise the three-byte value at HL
; with the candidate at DE. Borrow runs
; low to high; INC and DJNZ keep carry.
; Equality may copy identical bytes.
; Changes AF, BC, DE and HL.

DAGMAX:
  push hl        ; destination low
  push de        ; candidate low
  ld b,3         ; little-endian 24 bits
  xor a          ; initial borrow clear

DAM1:
  ld a,(de)
  sbc a,(hl)     ; propagate borrow
  inc hl         ; INC16 keeps carry
  inc de         ; so does this INC16
  djnz DAM1      ; DJNZ keeps carry
  pop hl         ; source low again
  pop de         ; destination low again
  ret c          ; candidate was smaller
  ld bc,3        ; equality copy is safe
  ldir           ; maximum, never sum
  ret

; HL is an extent entry's EX, after
; DAGKEY. Coalesce its end record, or
; insert its full key. Changes AF, BC,
; DE and HL.

DAGADD:
  call DAGREC    ; exact extent end
  call DAGFIND
  ld de,DCAND    ; header candidate
  jr nc,DAGMAX   ; coalesce same key
  ld de,(DNEXT)  ; the new node
  ld hl,DKEY     ; key then candidate
  ld bc,14       ; leave link separate
  ldir           ; filled before linked
  xor a          ; null new tail
  ld (de),a
  inc de
  ld (de),a
  inc de         ; the next free node
  ld hl,(DNEXT)  ; the new node
  ld (DNEXT),de
  ex de,hl       ; DE: the new node
  ld hl,(DLINK)  ; empty head/next word
  ld (hl),e      ; publish filled node
  inc hl         ; the link's high byte
  ld (hl),d      ; full sixteen-bit link
  ret

; Read FCBONE's marked-name maximum into
; its random-record bytes. A literal
; question mark keeps BDOS size's
; wildcard meaning. A marked name was
; put in the table by the same search.
; Changes AF, BC, DE and HL.

DAGGET:
  ld hl,FCBONE
  call DAGKEY    ; from copied anchor
  ld hl,DKEY     ; already masked
  ld b,11        ; literal wildcard test

DAGQ:
  ld a,(hl)
  cp '?'         ; raw wildcard anchor
  jr z,DAGWILD   ; not an exact-key size
  inc hl
  djnz DAGQ
  call DAGFIND   ; the marked key
  ld de,FCBONE+33
  ld bc,3        ; random record width
  ldir           ; maximum to caller FCB
  ret

; Maximise over the keys matching
; DKEY's masked wildcard pattern, which
; matches its own key at least. Writes
; FCBONE's random record; changes AF,
; BC, DE and HL.

DAGWILD:
  xor a          ; empty maximum
  ld (FCBONE+33),a
  ld (FCBONE+34),a
  ld (FCBONE+35),a
  ld hl,DNODE    ; not bucket heads

DAW1:
  ld de,(DNEXT)  ; the nodes' end
  or a
  sbc hl,de
  ret z          ; every node seen
  add hl,de      ; the node again
  push hl        ; node base for advance
  ld de,DKEY     ; wildcard pattern
  ld b,11        ; same width as BDOS

DAW2:
  ld a,(de)
  cp '?'
  jr z,DAW3      ; one-position wildcard
  cp (hl)        ; other bytes exact
  jr nz,DAWNEXT  ; not this full key

DAW3:
  inc hl
  inc de
  djnz DAW2      ; all eleven must match
  ex de,hl       ; candidate is node max
  ld hl,FCBONE+33
  call DAGMAX    ; unsigned maximum

DAWNEXT:
  pop hl         ; node base
  ld de,16       ; fixed node stride
  add hl,de
  jr DAW1
