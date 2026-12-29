; Return Z when the byte at HL is E or
; e beginning an exponent. Symbolic mode
; requires no preceding space and an
; optional sign then a digit; classic
; mode checks that no keyword starts
; here. BC, DE and HL survive; A changes.

tkIsE:
  ld a,(hl)
  and $DF
  cp 'E'
  ret nz         ; not an E
  ld a,(KwMode)
  or a
  jr nz,tkIsEC   ; classic mode
  dec hl
  ld a,(hl)
  inc hl
  cp 32
  jr z,tkIsENo   ; space before E
  cp 9
  jr z,tkIsENo   ; tab before E
  push hl
  inc hl
  ld a,(hl)
  cp '+'
  jr z,tkIsES
  cp '-'
  jr nz,tkIsED
tkIsES:
  inc hl
  ld a,(hl)
tkIsED:
  pop hl
  sub '0'
  cp 10          ; digit follows?
  jr c,tkIsEY
tkIsENo:
  or $FF         ; NZ: not an exponent
  ret
tkIsEY:
  xor a          ; Z: an exponent
  ret

tkIsEC:
  push bc
  push de
  push hl
  call kWord     ; does one?
  jr c,tkIExp    ; no: an exponent
  or $FF         ; a keyword: NZ
  jr tkIeNo

tkIExp:
  xor a          ; Z: an exponent

tkIeNo:
  pop hl
  pop de
  pop bc
  ret

; &H and hex digits: the value as a
; signed word, as crunch has it, a
; negative one after a D0h mark. A
; point after it makes it a number as
; written, its digits then the rest. An
; & with no H is copied.

tkHex:
  inc hl         ; past the &
  ld a,(hl)
  and $DF        ; an H or h
  cp 'H'
  jr z,thVal
  ld a,'&'       ; the & alone
  ld (de),a
  inc de
  jp tkLoop

thVal:
  inc hl         ; the first digit
  ld (CvOut),de  ; the writer
  ld de,0        ; the value so far

thDigit:
  ld a,(hl)
  cp 'a'         ; fold lower case
  jr c,thUp
  sub 32

thUp:
  sub '0'
  jr c,thDone    ; below the digits
  cp 10          ; 0 to 9
  jr c,thAdd
  sub 7          ; A follows 9
  cp 10          ; between 9 and A?
  jr c,thDone
  cp 16          ; past F?
  jr nc,thDone

thAdd:
  ex de,hl       ; HL = the value
  add hl,hl      ; up four bits
  add hl,hl
  add hl,hl
  add hl,hl
  or l           ; the digit in
  ld l,a
  ex de,hl
  inc hl         ; the next digit
  jr thDigit

; A negative word gets the mark and
; keeps its size.

thDone:
  call tkNumBnd
  bit 7,d        ; negative?
  jr z,thPos
  push hl
  ld hl,(CvOut)
  ld (hl),$D0    ; the mark
  inc hl
  ld (CvOut),hl
  pop hl
  xor a
  sub e          ; DE = its size
  ld e,a
  sbc a,a        ; the borrow
  sub d
  ld d,a

thPos:
  ld a,(hl)
  cp '.'         ; a point follows?
  jr z,thText
  bit 7,d        ; 32768?
  jr nz,thText
  jp pkInt

; As written: the value's digits, then
; the rest of the number.

thText:
  push hl        ; the source
  ld hl,(CvOut)
  ld (hl),BZNUM  ; the marker
  inc hl
  ld (LenPl),hl  ; its length's place
  inc hl
  ex de,hl       ; HL = value, DE writes
  call wDec      ; its digits, C many
  pop hl         ; the source
  ld b,0         ; no point or E yet
  jp tkTLoop

; Return Z when nothing but spaces and
; tabs lies between HL and the line's
; end, so the line has no body. AF
; changes.

; Packed variable-length dictionary below
; Win, high to low per entry:
;   meta = ((len-1) << 3) | kind
;   slot = 0..254
;   len bytes of first spelling (forward)
; On match, copy stored spelling over
; (PkName) in PkSrc so listing and save
; keep the first spelling. Return slot A.

bzTFind:
  ld a,(NameLen)
  dec a
  add a,a
  add a,a
  add a,a
  ld hl,FKind
  or (hl)
  ld c,a         ; C = target meta
  ld hl,(Win)

keyTest:
  call keyEnd
  jr z,bzTNew
keyScan:
  dec hl         ; meta
  ld a,(hl)
  ld e,a
  push bc
  call pkLen
  dec hl         ; slot
  sbc hl,bc      ; first character
  pop bc
  ld a,e
  cp c           ; kind and length
  jr nz,keyTest
  push bc
  ld a,(NameLen)
  ld b,a
  push hl
  ld de,(PkName)
  ld c,0         ; case changes
keyCmp:
  ld a,(de)
  cp (hl)
  jr z,keyEq
  inc c          ; changed bytes, <=16
  call upper
  push bc
  ld c,a
  ld a,(hl)
  call upper
  cp c
  pop bc
  jr nz,keyMiss
keyEq:
  inc hl
  inc de
  djnz keyCmp
  ld a,c
  or a
  call nz,spLog
  pop hl         ; entryStart
  ld de,(PkName)
  ld a,(NameLen)
  ld c,a
  ldir           ; B is zero after DJNZ
  pop bc
  ld a,(hl)      ; LDIR ended at slot
  jr keyCheck

keyMiss:
  pop hl         ; entryStart
  pop bc
  jr keyTest

; The dictionary may hold 510 entries.
; Z when HL reaches its bottom. Keep
; DE for the classic alias scan.
keyEnd:
  push de
  ld de,(MemTop)
  or a
  sbc hl,de
  add hl,de
  pop de
  ret

; A = meta. Allocate a zero-based slot
; in the label or variable budget. Only
; scalar strings have their own cells.
; Sweep rebuilds a subset, so only new
; names can reach the overflow exit.
newSlot:
  ld hl,nLabel
  or a
  jp m,cLab
  and 7
  ld hl,nNum
  cp 2
  jr nz,cOther
  inc hl
cOther:
  push hl
  ld hl,(nNum)
  ld a,l
  add a,h
  pop hl
  jr cCheck
cLab:
  ld a,(hl)
cCheck:
  inc a
  jp z,pkFull
  ld a,(hl)
  inc (hl)
  ret

bzTNew:
  ld a,c
  push bc
  call pkLen
  sbc hl,bc      ; first character
  dec hl         ; allow for slot
  dec hl         ; and meta
  ld (MemTop),hl
  ld de,(LResv)
  or a           ; clear borrow
  sbc hl,de      ; still above?
  jp c,pkFull
  add hl,de      ; restore entry start
  ex de,hl       ; DE = entryStart
  ld hl,(PkName)
  ldir           ; BC from pkLen
  pop bc         ; C = meta
  ld a,c
  call newSlot
  ld (de),a
  inc de
  ld b,a         ; keep slot
  ld a,c
  ld (de),a      ; store meta
  ld a,b
keyCheck:
  ld d,a         ; own slot
  ld a,(KwMode)
  or a
  call nz,impPair
  ld a,d
  ret

; Fold [PkName, HL) to lowercase in
; PkSrc. Preserves A, DE and HL.

tkLower:
  push af
  push de
  push hl
  ex de,hl       ; DE = end
  ld hl,(PkName)
tkLsLp:
  ld a,l
  cp e
  jr z,tkLsEnd   ; keyword <256 bytes
; Only matched words reach here. Their
; suffixes $, # and ( already have bit 5.
  set 5,(hl)
  inc hl
  jr tkLsLp
tkLsEnd:
  pop hl
  pop de
  pop af
  ret
