; BSS, ORG, DS, ALIGN, DB, DW
; and strings, plus END. Each handler is
; entered from operate with HL at its
; operands and ends at stmtEnd.

; Handlers by directive number; 0
; is EQU.

DIRTAB:   DW    erUnk   ; 0, EQU with no
                        ; name.
  DW doOrg
  DW doData      ; 2, DB.
  DW doData      ; 3, DW.
  DW doDs        ; 4, DS.
  DW doAlign     ; 5, ALIGN.
  DW alone       ; 6, CSTR.
  DW alone       ; 7, PSTR.
  DW alone       ; 8, ISTR.
  DW erDir       ; 9, INCBIN: not
                 ; supported.
  DW stmtEnd     ; 10, END: no output.
  DW doBss       ; 11, BSS.

; In BSS only DS and origins can move
; the cursor. END remains harmless.

bssOp:
  ld a,(de)
  cp $13+1       ; ORG.
  ret z
  cp $13+4       ; DS.
  ret z
  sub $13+10     ; END or BSS.
  cp 2
  ret c
  jp erDir

; BSS uses the same address record as
; ORG. PTR stays at IMAGE throughout.
; The span includes gaps between fixed
; structures. Its end may only advance.

doBss:
  call noDrv
  call conPos
  push hl
  call atBase    ; A slide always keeps
  jp nz,erDir    ; a non-empty tail.
  ld hl,(BSSHI)
  ld bc,(BSSLO)
  or a
  sbc hl,bc
  add hl,bc      ; Z still means empty.
  jr nz,.check
  ld (BSSLO),de

.check:
  ex de,hl
  or a
  sbc hl,de
  jp c,erBss
  add hl,de
  ex de,hl
  ld a,1
  ld (BSSON),a
  ld (BSSHI),de
  jr setBase

; Test for an empty image. Keep DE.

atBase:
  push de
  call lenOf
  pop de
  ret

; doOrg sets the cursor. Before any byte
; exists it only moves the base address,
; so several ORGs may precede the code.
; After bytes exist it may only go
; forward, and the gap fills with zeros
; in the output.

doOrg:
  call conAbs
  xor a
  ld (BSSON),a
  push hl
  call atBase
  jr nz,orgLater    ; Bytes exist.

; No: address DE will be at
; memory IMAGE.

setBase:
  ld (STA),de    ; Origin record.

movePc:
  call setDelta
  pop hl
  jp stmtEnd

orgLater:
  push de
  call here      ; DE is the cursor's
                 ; address.
  pop bc         ; BC is the target
                 ; address.
  ld h,b
  ld l,c
  or a
  sbc hl,de      ; HL is the gap from
                 ; cursor to target.
  jp c,erBack    ; Backward is refused.
  ld b,h
  ld c,l         ; BC is the gap.
  pop hl
  jp gap         ; Zeros to the target,
                 ; then the line's end.

; doDs handles DS count and DS
; count,fill. Without a fill the bytes
; are a gap, which is zeros in the file
; and no statement. With one they
; are emitted.

doDs:
  call conAbs
  ld a,(BSSON)
  or a
  jr z,.emit
  ld a,c         ; No negative counts.
  or a
  jp nz,erRng
  ld a,d
  or e
  call nz,waitData
  push hl
  ld hl,(BSSHI)
  add hl,de      ; Keep $ representable.
  jp c,erFull
  ld (BSSHI),hl
  ex de,hl
  jr movePc      ; No fill may follow.

.emit:
  ld b,d
  ld c,e         ; BC is the count.
  ld a,b
  or c
  call nz,waitData
  call skipB
  cp ','         ; A comma means there
                 ; is a fill byte.
  jr nz,gap      ; No comma: a gap, with
                 ; no statement.
  inc hl         ; HL moves to the next
                 ; item.
  push bc
  call exprCon
  call tsD1
  ld a,b
  call absQ      ; A kind is refused in
                 ; a driver.
  ld a,e         ; DS takes the low byte
                 ; of the fill.
  pop bc         ; BC is the count.
  jr fillD       ; Emit BC copies of the
                 ; low byte.

; doAlign pads with zeros up to the next
; multiple of the boundary. A boundary
; must be positive and a driver's must
; be absolute.

doAlign:
  call conPos
  ld a,d
  or e
  jp z,erRng     ; So is zero.
  ld a,b
  call absQ      ; A kind is refused in
                 ; a driver.
  push hl
  ld (VR),de
  call here      ; The cursor's address,
                 ; in DE.
  ld (VL),de
  xor a          ; Both are positive in
                 ; 24 bits.
  ld (VL+2),a
  ld (VR+2),a
  call divide    ; VA is cursor modulo
                 ; boundary.
  ld bc,(VA)
  ld a,b
  or c
  jr z,.none     ; On a boundary: no
                 ; padding.
  ld hl,(VR)
  sbc hl,bc      ; Boundary less
                 ; remainder.
  ld b,h
  ld c,l

.none:
  pop hl         ; On to gap with the
                 ; padding, perhaps
                 ; none.

; gap reserves BC bytes of zeros.

gap:
  call hxGap
  xor a          ; Zero is the gap's
                 ; byte.

; fillD emits BC copies of A at the
; cursor, then ends the statement.

fillD:
  ld (FILLB),a
  ld (SRCP),hl
  jp fullFil

; Require a non-negative constant.

conPos:
  call con0
  ld a,c
  or a
  ret z
  jp erRng

; con0 reads a directive's constant: DE
; its value, B its kind. conAbs refuses
; a kind in a driver as well, for ORG
; and DS: a driver cannot move, or size
; a space, by its page.

con0:
  call exprCon
  jp tsD0

conAbs:
  call con0
  ld a,b

; absQ takes a value's kind in A. A
; driver build refuses anything but
; absolute; other builds accept every
; kind. Changes A.

absQ:
  or a
  ret z          ; Absolute passes
                 ; always.

noDrv:
  ld a,(DRVMODE)
  or a
  ret z          ; Not a driver: any
                 ; kind passes.
  jp erRel       ; Refused in a driver.

; doData emits a list of bytes and
; strings for DB, or of little-endian
; words for DW: STKIND is 1 or 2. A
; forward value leaves zeros and a
; pending reference; a DB value gives
; its low byte. $ moves item by item.

doData:
  call roomQ     ; A long line needs
                 ; room item by item.
  call tsOff     ; The item's offset.
  call skipB
  cp '"'         ; A double quote starts
                 ; a string item.
  jr nz,.value
  ld a,(STKIND)
  dec a          ; DW has no strings:
                 ; expr refuses it.
  jr nz,.value
  call string    ; A is 0: a plain
                 ; string.
  call tsStr
  jr .more

.value:
  call waitData  ; Waiting labels are
                 ; data.
  call expr
  push hl        ; HL is kept while the
                 ; field is made.
  bit 7,b        ; A forward value
                 ; leaves zeros.
  jr z,.put
  ld de,0

.put:
  ld hl,(PTR)
  push hl        ; The field's start.
  ld (hl),e      ; Low byte first.
  inc hl
  ld c,FK_TRNC
  ld a,(STKIND)
  dec a
  jr z,.size
  ld (hl),d      ; A word's high byte.
  inc hl
  ld c,FK_WORD

.size:
  ld (PTR),hl    ; The cursor moves past
                 ; the field.
  pop de
  call dataRef
  ld a,(STKIND)  ; DB's field is kind 3,
                 ; DW's is 1.
  add a,a
  neg
  add a,5
  call tsItem
  pop hl

.more:
  call skipB
  cp ','         ; A comma means another
                 ; item.
  jp nz,stmtEnd
  inc hl
  jr doData

; dataRef marks a data field for a
; driver, or queues its reference. Takes
; C the field's kind if plain, DE the
; field, B the value's kind, and FSYM,
; FADD and FCOL from expr.

dataRef:
  bit 7,b
  jp z,markF
  call pendK
  ld hl,(FSYM)   ; The symbol the field
                 ; waits on.
  ld bc,(FADD)   ; Addend into C, column
                 ; into B.
  jp pendH

; CSTR, PSTR and ISTR take one string
; on a statement, each with its own
; ending mode for string: 1 a zero,
; 2 a leading count, 3 bit 7 set on
; the last byte.

; alone requires the one quoted string,
; and ends the statement. CSTR, PSTR and
; ISTR come here from DIRTAB with A
; twice their number, 12 to 16.

alone:
  rrca           ; Their mode, 1 to 3.
  sub 5
  ld b,a         ; B is the mode over
                 ; skipB.
  call skipB     ; The quote must come
                 ; first.
  cp '"'         ; A string form without
                 ; a string is an error.
  jp nz,erStr
  ld a,b
  call string    ; The string's bytes go
                 ; out.
  jp stmtEnd     ; The statement ends
                 ; here.

; waitAdd makes the global label whose
; record is HL wait for its class. A
; private label is not in the file. HL
; and the other registers are kept.

waitAdd:
  push af
  push bc
  push de
  ld b,h         ; BC is the record.
  ld c,l
  ld a,(PRIVF)
  or a
  jr nz,.keep    ; Private: no class.
  ld a,(WAITC)
  cp WAIT_MAX
  jr nc,.keep    ; A full run: the rest
                 ; read as code.
  add a,a        ; Two bytes an entry.
  ld e,a
  ld d,0
  ld hl,WAITN
  add hl,de      ; HL at the new entry.
  ld (hl),c
  inc hl
  ld (hl),b
  ld hl,WAITC
  inc (hl)       ; One more label waits.

.keep:
  ld h,b         ; HL is the record.
  ld l,c
  pop de
  pop bc
  pop af
  ret

; waitData marks the labels waiting for
; their class as data, and ends the
; wait. Every register is kept.

waitData:
  push af
  push bc
  push de
  push hl
  ld a,(WAITC)
  or a
  jr z,.done
  ld b,a         ; B counts the entries.
  ld hl,WAITN

.loop:
  ld e,(hl)      ; DE is the record.
  inc hl
  ld d,(hl)
  inc hl
  push hl        ; The next entry waits.
  ex de,hl       ; HL is the record.
  ld de,RFLAG
  add hl,de      ; HL at its flags.
  set 0,(hl)     ; FLDATA: data.
  pop hl         ; The next entry.
  djnz .loop
  xor a
  ld (WAITC),a

.done:
  jp popRet      ; All four back.
