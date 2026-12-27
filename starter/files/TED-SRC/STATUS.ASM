; TED screen routines from renSta.

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorRenderStatus
; The row contains TED, the unpadded
; filename, the dirty marker and either
; the position or a pending message,
; which takes the position's place. A
; message is always shown whole: the
; base name is cut first, keeping the
; extension, then the filename is
; dropped, then the TED prefix.

renSta:
  ld hl,(Cursor)
  ld (DisLasCu),hl

; Measure the message and its separator
; by counting cells only.

  ld hl,$0100
  ld (RenCou),hl
  call staMes
  ld a,(RenCou)
  ld (StaMesCe),a
  or a
  jr nz,.named
  ld a,(Columns)
  cp 33
  jr nc,.named
  call staPosN   ; Count the position.
  ld a,(Columns)
  ld hl,RenCou
  sub (hl)
  cp 15          ; Five name cells.
  jr c,.shortKey
  sub 10         ; Marker, hint, space.
  ld de,StaHelp+1
  jr .nameCap

.shortKey:
  sub 5
  ld de,StaF1

.nameCap:
  cp 8
  jr c,.nameLen
  ld a,8

.nameLen:
  push de
  push af
  ld de,StaPre+5
  call staBeg
  ld hl,Fcb+1
  ld b,8
  pop af
  ld c,a
  call staNamPa
  ld a,(Flags)
  and FLADIR
  ld a,' '
  jr z,.shortPos
  ld a,'*'

.shortPos:
  rst $10
  pop de
  call staTex
  ld a,' '
  rst $10
  call staPosN
  jp staFil

.named:
  ld hl,Fcb+1
  ld b,8
  call staCou
  ld d,c
  ld hl,Fcb+9
  ld b,3
  call staCou
  ld a,c
  or a
  jr z,.extRe
  inc c

; EditorStatusExtensionReady

.extRe:

; D is the base length and C the
; extension with its dot. E is the
; number of base bytes shown, where 255
; shows them all.

  ld e,255
  ld a,(StaMesCe)
  or a
  jr z,.layPr
  ld b,a
  ld a,(Columns)
  sub b
  ld b,a
  sub 7
  jr c,.noNam
  sub c
  jr c,.noNam
  jr z,.noNam
  cp d
  jr nc,.layPr
  ld e,a

; EditorStatusLayoutPrefix

.layPr:
  ld d,1
  jr .layRe

; EditorStatusNoName

.noNam:
  ld e,0
  ld a,b
  cp 6
  sbc a,a
  inc a
  ld d,a

; EditorStatusLayoutReady

.layRe:
  ld hl,StaPre
  ld a,d
  or a
  jr nz,.preRe
  ld hl,StaPre+5

; EditorStatusPrefixReady

.preRe:
  push de
  ex de,hl
  call staBeg
  pop de
  ld a,e
  or a
  jr z,.namDo
  call staName

; EditorStatusNameSpace

.namSp:
  ld a,' '
  rst $10

; EditorStatusNameDone

.namDo:
  ld a,(Flags)
  and FLADIR
  ld a,' '
  jr z,.dirRe
  ld a,'*'

; EditorStatusDirtyReady

.dirRe:
  rst $10
  ld a,(StaMesCe)
  or a
  jr nz,.mesSh
  ld a,' '
  rst $10
  ld a,' '
  rst $10
  call staPosN
  jr .hinCh

; EditorStatusMessageShown

.mesSh:
  call staMes
  jp staFil

; EditorStatusHintsCheck

.hinCh:

; Key hints appear only when they fit in
; the remaining cells.

  ld a,(Columns)
  ld hl,RenCou
  sub (hl)
  cp STAHINLE
  ld de,StaHin
  jr nc,.hint
  cp 9
  jr c,.hintDone
  ld de,StaHelp

.hint:
  call staTex

.hintDone:
  jp staFil

; Print the name with up to E stem
; characters, then the extension.

staName:
  ld hl,Fcb+1
  ld b,8
  ld c,e
  call staNamPa
  ld a,(Fcb+9)
  cp ' '
  ret z
  ld a,'.'
  rst $10
  ld hl,Fcb+9
  ld b,3
  ld c,255
  jp staNamPa

; Count the non-space bytes among the B
; Fcb name bytes at HL into C.
;@ROUTINE in B,HL out A,C,carry,zero clobbers sign,parity,halfCarry,B,HL
; EditorStatusCount

staCou:
  ld c,0

; EditorStatusCountLoop

.couLo:
  ld a,(hl)
  cp ' '
  jr z,.couSk
  inc c

; EditorStatusCountSkip

.couSk:
  inc hl
  djnz .couLo
  ret

; Output at most C of the B Fcb name
; bytes at HL, omitting padding spaces.
;@ROUTINE in B,C,HL out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusNamePart

staNamPa:
  ld a,(hl)
  cp ' '
  jr z,.namSk
  ld a,c
  or a
  jr z,.namSk
  dec c
  ld a,(hl)
  push hl
  push bc
  rst $10
  pop bc
  pop hl

; EditorStatusNameSkip

.namSk:
  inc hl
  djnz staNamPa
  ret

; Compact absolute source position. Line
; and column are one-based; column is
; the visual column after tab expansion,
; matching the existing layout model.
; The status row is the only
; presentation surface; no position
; is persisted.
;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusPositionNumber

staPosN:
  ld a,'L'
  rst $10
  ld hl,(LayTopLi)
  ld a,(CurScrRo)
  ld e,a
  ld d,0
  inc de         ; One-based row.
  xor a
  add hl,de
  adc a,0        ; Include line 65536.
  call staDec24
  ld a,' '
  rst $10
  ld a,'C'
  rst $10
  ld hl,(LayCol)
  inc hl
  ld a,h
  or l
  ld a,(LayCol+2)
  jr nz,.posC
  inc a

; EditorStatusPositionColumn

.posC:

; Output an unsigned 24-bit value in
; decimal without leading zeroes. The
; final units place is forced, so zero
; is rendered as "0". ScratchA/B hold
; the remaining low word/high byte and
; ScratchC+1 is the started flag.
;@ROUTINE in A,HL out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorStatusDecimal24

staDec24:
  ld (ScratchA),hl
  ld (ScratchB),a
  xor a
  ld (ScratchC+1),a
  ld hl,StaPows
  ld bc,$0501    ; Five places. Only
                 ; 100000 needs C=1.

.place:
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  push hl
  push bc
  call staDecPl
  pop bc
  pop hl
  ld c,0
  djnz .place
  ld a,(ScratchA)
  add a,'0'      ; Always show units.
  rst $10
  ret

; EditorStatusDecimalPlace

staDecPl:
  ld b,0

; EditorStatusDecimalSubtract

.declo:
  ld a,(ScratchB)
  ld hl,(ScratchA)
  rst $28
  sbc a,c
  jr c,.decDi
  inc b
  ld (ScratchA),hl
  ld (ScratchB),a
  jr .declo

; EditorStatusDecimalDigit

.decDi:
  ld a,b
  or a
  jr nz,.decOu
  ld a,(ScratchC+1)
  or a
  ret z

; EditorStatusDecimalOutput

.decOu:
  ld a,b
  add a,'0'
  rst $10
  ld a,1
  ld (ScratchC+1),a
  ret

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusFill

staFil:
  ld a,(Columns)
  ld hl,RenCou
  cp (hl)
  jr z,.fil1
  ld a,' '
  rst $10
  jr staFil

; EditorStatusFilled

.fil1:
  xor a
  ld (TrmAtt),a
  jr posCur

;@ROUTINE in DE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusBegin

staBeg:
  push de
  ld a,(TexRows)
  call trmAt0
  ld a,$80       ; Reverse video.
  ld (TrmAtt),a
  ld hl,0
  ld (RenCou),hl
  pop de
  jr staTex

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusMessage

staMes:
  ld a,(Status)
  or a
  ret z
  jp m,.mesTb    ; One from StaMsg.
  cp STAERR
  jr z,.mese
  cp STASAVCO
  ret c          ; None for the others
                 ; below the save codes.
  ld de,StaSavFa
  call staSepTe
  ld a,(Status)
  push af
  rrca
  rrca
  rrca
  rrca
  call staHexNi
  pop af
  jr staHexNi

.mese:
  ld de,StaSpt
  call staSepTe
  jp staErm

; Past one 0 for each message before
; the code's.

.mesTb:
  and $7F
  ld b,a
  ld de,StaMsg
  jr z,staSepTe

.mesSk:
  ld a,(de)
  inc de
  or a
  jr nz,.mesSk
  djnz .mesSk

; Two separator cells after the dirty
; marker, then the text at DE.
;@ROUTINE in DE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusSeparatedText

staSepTe:
  push de
  ld a,' '
  rst $10
  ld a,' '
  rst $10
  pop de
  jr staTex

;@ROUTINE in DE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusText

staTex:
  ld a,(de)
  or a
  ret z
  inc de
  push de
  rst $10
  pop de
  jr staTex

; Output one status cell in A. Cells
; beyond the screen width are dropped. A
; nonzero high byte of RenderCount
; counts cells without output.
;@ROUTINE in A out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusByte

; RST 2's slot holds LD C,A and LD
; A,(Columns), then jumps here.

staByt:
  ld hl,RenCou
  cp (hl)
  ret z
  inc (hl)
  inc hl
  ld a,(hl)
  or a
  ret nz
  ld a,c
  jp trmChr

;@ROUTINE in A out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorStatusHexNibble

staHexNi:
  call hexDig
  rst $10
  ret

;@ROUTINE out A,carry,zero clobbers sign,parity,halfCarry,BC,DE,HL
; EditorPositionCursor

posCur:
  ld hl,(CurScrRo)
  jp trmAt

; A to the console at once. The
; presenter writes the shadow screen
; with trmChr instead.
;@ROUTINE in A out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorOutputByte

outByt:
  ld e,a
  ld c,6
  jp callBdos

;@ROUTINE in DE out A clobbers carry,zero,sign,parity,halfCarry,BC,DE,HL
; EditorOutputText

outTex:
  ld a,(de)
  cp '$'
  ret z
  inc de
  push de
  call outByt
  pop de
  jr outTex

; EditorScreenCodeEnd

scrCodEn:
