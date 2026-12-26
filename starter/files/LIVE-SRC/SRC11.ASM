KwTab:    DB    "A B C D E H L I R Z P"
          DB    " M "
          DB    "BCDEHLSPAFIXIYNZNCPOPE"
KWN       EQU   23

; HL the entry, in NmRec, of entry HL of
; the section at record DE: 8 a record.

ent:
  ld a,l
  and 7
  push af
  srl h
  rr l
  srl h
  rr l
  srl h
  rr l
  add hl,de
  ld de,(NmTag)
  or a
  sbc hl,de
  add hl,de
  jr z,.have
  ld (NmTag),hl
  ld de,TbFcb
  ld bc,NmRec
  call recRead
  ld a,7         ; Not read.
  jp c,asErr

.have:
  pop af
  add a,a
  add a,a
  add a,a
  add a,a
  ld l,a
  ld h,0
  ld de,NmRec
  add hl,de
  ret

; A reference in a record: HL its
; number, carry if private.

sRef:
  call sWord
  bit 6,h
  call nz,sByte  ; Its case.
  ld a,h
  rlca
  push af
  and $7E
  rrca
  ld h,a
  pop af
  ret

; A count: a byte, or 255 and a word.
; HL.

sCount:
  call sByte
  ld l,a
  ld h,0
  inc a
  ret nz

; A word of the statements. HL.

sWord:
  call sByte
  ld l,a
  call sByte
  ld h,a
  ret

; Skip to the record's end, SEnd.

sSkip:
  ld hl,(SEnd)
  ld de,(SPos)
  or a
  sbc hl,de
  ret z

; Skip HL bytes.

sSkipN:
  ld a,h
  or l
  ret z
  call sByte
  dec hl
  jr sSkipN

; A the next byte of the statements.
; Keeps BC, DE and HL.

sByte:
  push hl
  push de
  ld hl,(SPos)
  ld de,(SEnd)
  or a
  sbc hl,de
  pop de
  pop hl
  ld a,7
  jp z,asErr

; Only a length prefix can start at
; the end of the previous record.

sRaw:
  push bc
  push de
  push hl
  call sLimit
  ld a,7
  jp nc,asErr
  ld a,(SLeft)
  or a
  jr nz,.have
  ld hl,(SRec)
  push hl
  inc hl
  ld (SRec),hl
  pop hl
  ld de,TbFcb
  ld bc,OutBuf
  call recRead
  ld a,7
  jp c,asErr
  ld hl,OutBuf
  ld (SPtr),hl
  ld a,128

.have:
  dec a
  ld (SLeft),a
  ld hl,(SPos)
  inc hl
  ld (SPos),hl
  ld a,h
  or l
  jr nz,.same
  ld hl,SPage
  inc (hl)

.same:
  ld hl,(SPtr)
  ld a,(hl)
  inc hl
  ld (SPtr),hl
  pop hl
  pop de
  pop bc
  ret

NoTbgIn:  DB    "No version 4 NAME.TBG"
          DB    0
DestExt:  DB    "X01X02X03X04$$$ASM",0
Exists:   DB    "Source or work exists"
          DB    0
TooMany:  DB    "Too many names",0
NoRoom:   DB    "No room",0
NoImage:  DB    "Image not read",0
BadSum:   DB    "Image and TBG differ",0
NoMake:   DB    "Project not made ",0
Nothing:  DB    0
Made:     DB    "Project made",0

ImType:   DS    3   ; The image's type.
SecTab:   DS    4   ; By kind: first
StHigh    EQU   SecTab
SPage     EQU   SecTab+1
NmFirst:  DS    2   ; record, length.
NmLen:    DS    6
PvFirst:  DS    2
PvLen:    DS    2
StFirst:  DS    2
StLen:    DS    14
ImOrg:    DS    2
ImLen:    DS    2
ImSum:    DS    2
ImCap:    DS    2
ImMap:    DS    2   ; Symbols by name.
ImBuf:    DS    2   ; The image, read.
ImTop:    DS    2   ; DMA limit.
ImNames:  DS    2
NmN:      DS    2
PvN:      DS    2
NmTag:    DS    2   ; NmRec's record.
ImPb:     DS    2   ; The scope's base.
ImX:      DS    2
ImF:      DS    2
ImKb:     DS    1
ImK:      DS    1
ImCnt:    DS    2
ImOff:    DS    1
ImFb:     DS    1
SRec:     DS    2   ; The statements.
SLeft:    DS    1
SPtr:     DS    2
SPos:     DS    2
SEnd:     DS    2
RnHex:    DS    1
RnI:      DS    1
RnBase:   DS    10
RnSuf:    DS    3
TbFcb:    DS    FCBLEN
ImFcb:    DS    FCBLEN
NmRec:    DS    128
