; A four-byte entry holds a number
; and code address. Explicit numbers
; ascend as entries grow downwards.
; An IF may need the address of the
; next unnumbered body. FA00 marks
; this continuation for nextLine only.
; The symbol arena
; grows up from COMEND, and SLimit
; follows NEND, so one check keeps the
; two apart. Pass 1 appends each entry
; with its address, already final since
; every statement's code has the same
; length in both passes. Pass 2 checks
; each line against its entry.

; Start an empty line table under the
; TPA's top and an empty symbol arena
; from COMEND up to it. NPHASE, which
; only the build tools read, becomes 2.
; Bounds sInit refuses are capacity.
; Main registers change.

stInit:
  ld hl,(6)      ; the TPA's top
  ld (NBASE),hl  ; the table's top
  ld (NEND),hl   ; no entries yet
  ex de,hl       ; the symbols' limit
  ld hl,COMEND   ; and their base
  call sInit
  jp c,capacity
  ld a,2         ; the tables are set
  ld (NPHASE),a
  ret

; Note line NUMBER, whose code starts at
; POS. scan has checked that the numbers
; ascend. Pass 1 appends an entry, which
; is capacity if it would meet the
; symbols. Pass 2 takes the next entry
; and requires the same number and
; address, else changed. Main registers
; change, so the caller keeps its source
; cursor.

lNote:
  ld a,(PASS)
  cp 1           ; pass 1 appends
  jr nz,lBound
  ld hl,(NEND)
  ld de,4        ; one entry
  or a
  sbc hl,de      ; the new entry
  jp c,capacity  ; below address 0
  ld (NNEW),hl
  ld de,(Send)   ; the symbols' end
  or a
  sbc hl,de      ; still above them?
  jp c,capacity
  ld hl,(NNEW)
  ld de,(NUMBER)
  ld (hl),e      ; the line number
  inc hl
  ld (hl),d      ; its high byte
  inc hl
  ld de,(POS)
  ld (hl),e      ; its code's address
  inc hl
  ld (hl),d      ; its high byte
  ld hl,(NNEW)   ; the table's new end
  ld (NEND),hl
  ld (LCURSOR),hl

; Symbols may grow only up to here.

  ld (SLimit),hl
  ret            ; appended

; Pass 2 steps down one entry per
; entry and requires the same
; number at the same address.

lBound:
  ld hl,(LCURSOR)
  ld de,(NEND)
  or a
  sbc hl,de      ; entries left below?
  jp z,changed   ; an extra line
  jp c,changed   ; past the table
  ld hl,(LCURSOR)
  ld de,4        ; one entry down
  or a
  sbc hl,de      ; this line's entry
  ld (LCURSOR),hl
  ld e,(hl)      ; DE = its number
  inc hl
  ld d,(hl)      ; its high byte
  inc hl         ; the address word
  push hl        ; kept
  ld hl,(NUMBER)
  or a
  sbc hl,de      ; the same number?
  pop hl
  jp nz,changed  ; it changed
  ld de,(POS)
  ld a,(hl)
  cp e           ; the same address?
  jp nz,changed
  inc hl
  ld a,(hl)
  cp d           ; the high bytes?
  jp nz,changed
  ret            ; both agree

; Look up line DE. Return carry clear
; and HL its code's address, or carry
; set and HL zero when there is no such
; line. In pass 1 a line not yet read is
; not in the table. Pass 2 finds every
; line. AF, BC, DE and HL change.

lLookup:
  ld (LTARGET),de
  ld hl,(NBASE)  ; above the first entry

lFind:
  ld de,(NEND)
  push hl        ; the entry above
  or a
  sbc hl,de      ; past the last entry?
  pop hl
  jr z,lMissing  ; then it is absent
  ld de,4        ; one entry down
  or a
  sbc hl,de      ; the next entry
  ld c,(hl)      ; BC = its number
  inc hl
  ld b,(hl)      ; its high byte
  dec hl
  ld a,b         ; IF continuation has
  cp $FA         ; no numeric target
  jr nc,lFind
  push hl        ; the entry
  ld hl,(LTARGET)
  or a
  sbc hl,bc      ; unsigned order
  pop hl
  jr z,lFound
  jr c,lMissing  ; past the line wanted
  jr lFind       ; try the next line

lFound:
  inc hl
  inc hl         ; the address word
  ld e,(hl)      ; DE = the address
  inc hl
  ld d,(hl)
  ex de,hl       ; HL = the code
  or a           ; found: carry clear
  ret

lMissing:
  ld hl,0        ; no such line
  scf            ; absent
  ret

; Labels. A name then a colon at the
; start of a row's body is a label for
; the row. It has a row of its own in
; the symbols, so a variable may share
; its name.

; Note the label that starts the body at
; HL, if there is one, and return HL
; after its colon. Otherwise HL is only
; past spaces. The label's code starts
; at POS, as the row's does. Pass 1
; records it, and a second label of the
; name is lbDup. Pass 2 checks it. Main
; registers change.

lbRow:
  rst $20
  call nmNotDig  ; a letter?
  ret nc
  push hl
  call nmScan
  rst $20
  pop hl
  cp ':'         ; a label?
  ret nz
  call lbCell    ; DE = its code
  rst $20
  inc hl         ; past the colon
  push hl
  ld hl,(POS)
  ld a,(PASS)
  dec a          ; pass 1 records it
  jr nz,lbCheck
  ld a,d
  or e           ; recorded already?
  jp nz,lbDup
  ex de,hl       ; DE = this address
  ld hl,(CVROW)
  inc hl
  inc hl
  inc hl
  inc hl         ; the row's address
  ld (hl),e
  inc hl
  ld (hl),d
  pop hl
  ret

lbCheck:
  call chkSame   ; HL = DE or changed
  pop hl
  ret

; Return Z when the name at HL, a
; letter, starts an assignment: =, a
; bracket or a type suffix follows it.
; HL survives. AF, BC and DE change.

lbSet:
  push hl
  call nmScan
  rst $20
  pop hl
  cp $B2         ; the = token
  ret z
  cp '('         ; an array element
  ret z
  cp '$'
  ret z
  cp '%'
  ret

; Point LCURSOR above the first entry,
; for the start of a pass. Only HL
; changes. The flags survive.

lReset:
  ld hl,(NBASE)  ; above the first entry
  ld (LCURSOR),hl
  ret            ; LCURSOR = NBASE

; At the end of a pass, require every
; entry to have been met: a line pass 2
; did not find means the source changed,
; as an extra line does, so changed. In
; pass 1 this always holds. AF, DE and
; HL change.

lClose:
  ld hl,(LCURSOR)
  ld de,(NEND)

chkSame:
  or a
  sbc hl,de      ; every entry met?
  jp nz,changed  ; one was not
  ret            ; all met
