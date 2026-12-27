; File-reference parsing, page-zero
; preparation and output wrappers.

; Prepare transient page zero after a
; successful load. Input (ARGSTRT) is
; the bounded zero-ended argument tail.
; Save its original start, parse into
; FCBONE/FCBTWO, then copy the full tail
; with length at 0080h and zero after
; it. Set DMA=0080h through BDOS 26.
; FCBBASE/scratch and AF/BC/DE/HL may
; change.

PREPPAGE:

; Both parses ignore carry. An early
; error can leave the next parse at the
; same byte and partial FCB contents.
; The 36-byte areas at 005Ch/006Ch
; overlap. The second reaches 008Fh.
; Copy the original tail only after both
; parses.

  ld hl,(ARGSTRT)
  push hl        ; tail before trimming
  call SKIPSP
  ld de,FCBONE   ; first default FCB
  call PARSEFCB  ; ignore parser carry
  call SKIPSP
  ld de,FCBTWO   ; overlapping FCB
  call PARSEFCB  ; ignore parser carry
  pop hl
  ld de,CMDTAIL+1
  ld b,0

TAILLOOP:
  ld a,(hl)
  or a
  jr z,TAILDONE  ; zero-ended piece
  ld (de),a
  inc hl
  inc de
  inc b
  jr TAILLOOP

TAILDONE:
  ld a,b

  ld (CMDTAIL),a
  xor a
  bit 0,d        ; 127 fills page zero
  jr nz,tailFull
  ld (de),a      ; zero after tail

tailFull:
  ld de,CMDTAIL
  ld c,26        ; 26: default DMA
  jp BDOS

; Parse from HL into 36 writable FCB
; bytes at DE, saved in FCBBASE.
; Initialise drive=0, eleven name/type
; spaces and 24 trailing zero bytes.
; Empty input succeeds with a blank FCB.
; Uppercase A..P before a colon encodes
; drive 1..16.
; On success HL reaches the delimiter.
; Invalid drive leaves it at the token
; start. Field errors follow PARFLD.
; AF/B/DE change, C is preserved and HL
; is the position result. Errors can
; leave partial copied fields.

PARSEFCB:

  ld (FCBBASE),de
  push de        ; keep destination base
  xor a
  ld (de),a      ; logical default drive
  inc de
  ld b,11
  ld a,SPACE     ; blank name/type

FCBSPACE:
  ld (de),a
  inc de
  djnz FCBSPACE
  xor a

; Clear EX/S1/S2/RC, allocation map, CR
; and random fields before reuse. A
; stale CR could make a later COM load
; start at record one instead of zero.

  ld b,24        ; clear trailing state

FCBZERO:
  ld (de),a
  inc de
  djnz FCBZERO
  pop de         ; recover FCB base
  ld a,(hl)
  or a
  ret z          ; empty token: success
  inc hl
  ld a,(hl)      ; drive colon position
  dec hl
  cp ':'
  jr nz,FCBNAME  ; no prefix: default
  ld a,(hl)
  sub 'A'        ; A..P to 0..15
  cp 16
  jr nc,PLEND    ; not A..P: carry
  inc a
  ld (de),a      ; FCB drive 1..16
  inc hl
  inc hl         ; past drive prefix

; Parse eight name slots through PARFLD.
; Propagate carry errors. After a dot,
; advance DE by unfilled B slots to the
; type field, including address carry,
; then parse three slots. Otherwise
; return carry clear. FCBDRBAD rejects
; all drive letters outside A..P,
; including below A.

FCBNAME:
  inc de         ; name field
  ld b,8         ; positive name bound
  call PARFLD
  ret c          ; propagate field error
  ld a,(hl)
  cp '.'
  jr z,FCBDOT    ; type follows dot
  or a           ; successful parse
  ret

FCBDOT:
  inc hl
  ld a,e
  add a,b        ; skip unfilled slots
  ld e,a
  jr nc,FCBTYP
  inc d          ; type address carry

FCBTYP:
  ld b,3         ; positive type bound

; Parse a field with positive B=8 or 3,
; source HL and destination DE. FCBEND
; defines delimiters. A star enters
; PARSTAR. Validate other bytes before
; copying.
; Forbidden bytes return carry at that
; byte. A full field succeeds only
; before a delimiter. Otherwise scan to
; one and return carry. Success: Z/carry
; clear, A/HL at delimiter, DE after
; output and B slots left. C is
; preserved.

PARFLD:
  call FCBEND    ; test exact delimiter
  ret z          ; short field succeeds
  cp '*'
  jr z,PARSTAR   ; expand field suffix
  call VALIDCHR  ; validate copied byte
  ret c          ; early invalid byte
  ld (de),a
  inc de
  inc hl
  djnz PARFLD    ; bounded field copy

  call FCBEND
  ret z          ; exactly full succeeds

PARLONG:
  inc hl
  call FCBEND
  jr nz,PARLONG  ; overlong: scan to end

PLEND:
  scf            ; overlong, bad drive
  ret

; Require an unambiguous parsed name at
; (FCBBASE). Reject first name byte
; SPACE or '?' in any of the 11
; name/type bytes. Parsed stars have
; expanded to question marks. Raw stars
; are not scanned here.
; Preserve BC/HL/DE. Return carry for
; rejection through CHRRET. A is not
; preserved.

UNAMBIG:
  push hl
  push bc
  ld hl,(FCBBASE)
  inc hl
  ld a,(hl)
  cp SPACE
  jr z,CHRRET    ; blank name rejected
  ld bc,11       ; name/type scan length
  ld a,'?'
  cpir           ; find parsed wildcard
  jr CHRRET

; Test input A against BADCHARS' 13-byte
; blacklist. Dot/equals are separate
; delimiters. Question/star are grammar.
; No other control/high-bit filtering is
; added here.
; Preserve A/BC/HL. Change F. CHRRET
; sets carry for membership.

VALIDCHR:
  push hl
  push bc
  ld hl,BADCHARS
  ld bc,13       ; 13 forbidden bytes
  cpir           ; membership -> Z

; Shared scan return: callers pushed HL
; then BC, so BC is above HL. Pop BC
; then HL. Incoming Z returns carry set.
; Incoming NZ uses OR A to clear carry.
; VALIDCHR preserves input A. UNAMBIG
; does not.

CHRRET:
  pop bc
  pop hl
  scf            ; carry for match
  ret z          ; incoming Z
  or a           ; nonmatch: carry clear
  ret

; Expand a star into positive B
; remaining slots at DE, filling '?' and
; leaving B=0. Advance HL past the star
; and skip its suffix to an FCBEND
; delimiter without further validation.
; Return PARFLD's successful
; delimiter/flags result.

PARSTAR:
  ld a,'?'

STARLOOP:
  ld (de),a
  inc de
  djnz STARLOOP  ; positive B slots
  inc hl

PARIGN:
  call FCBEND    ; delimiter test only
  ret z
  inc hl
  jr PARIGN

; Read (HL) without advancing. Zero,
; SPACE, '=' and '.' return Z/carry
; clear with that byte in A. Other bytes
; return NZ with flags from CP '.'.
; Changes AF only.

FCBEND:
  ld a,(hl)
  or a
  ret z          ; zero delimiter
  cp SPACE
  ret z          ; SPACE delimiter
  cp '='         ; equals delimiter
  ret z
  cp '.'         ; dot delimiter
  ret            ; other byte: NZ

; Skip literal SPACE bytes from HL.
; Return A=(HL), NZ and carry if the
; first other byte is below SPACE,
; including zero. Callers needing
; end-of-line Z must OR A. Changes AF
; and HL.

SKIPSP:
  ld a,(hl)
  cp SPACE       ; flags from CP SPACE
  ret nz         ; NZ even at zero
  inc hl         ; literal spaces only
  jr SKIPSP

; Print the dollar-ended string at DE
; through BDOS 9. Tail-enter BDOS
; without a private save frame. Changes
; AF/BC/DE/HL according to BDOS.

PUTSTR:
  ld c,9         ; 9: dollar string
  jp BDOS

; Print E through BDOS 2 with OUTCHAR
; bookkeeping.
; Save/restore BC/HL around the call.
; AF/DE may change. Callers rely on that
; traversal/count preservation.

PUTCHAR:
  push bc
  push hl
  ld c,2         ; 2: character E
  call BDOS
  pop hl
  pop bc
  ret

; Compare B bytes at DE and HL. Z: all
; match. Changes A/B/DE/HL.

tsMatch:
  ld a,(de)      ; expected byte
  cp (hl)
  ret nz         ; mismatch
  inc de
  inc hl
  djnz tsMatch
  ret
