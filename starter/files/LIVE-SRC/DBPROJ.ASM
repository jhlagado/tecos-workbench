; The project's files, read only here.
; Each entry has fresh work between the
; session and this image. A checkpoint
; for each 128 lines.

ProjBase  EQU   Hdr-PROJSIZE

; The tables shared with the Editor are
; at the slot's bottom: a value and two
; bits of state for each slot, then
; line, offset and first reference for
; each 128 lines. PjLen starts the
; header's words.

Vals      EQU   StopEnd
States    EQU   Vals+ValBytes
Cks       EQU   States+StBytes
CkN       EQU   Cks+480
PjLen     EQU   CkN+2
LinCount  EQU   PjLen+4
RefCount  EQU   LinCount+2
Capacity  EQU   RefCount+2
PjSyms    EQU   Capacity+2

; binds breakpoints

MapId     EQU   LinCount

; State that no copy of the map meets.

MapWork   EQU   ProjBase+MapBytes
LinMark   EQU   MapWork+37
TeaFile   EQU   MapWork+96
LinFile   EQU   TeaFile+36
RefFile   EQU   LinFile+36
SymFile   EQU   RefFile+36
LinBuf    EQU   SymFile+36
rowData   EQU   LinBuf+130
RefBuf    EQU   rowData+137

; Eight tagged records end at Hdr-88.

; Written before use after entry I/O.
; The F2 transfer reclaims these only
; once all debugger I/O has finished.

FieldAt   EQU   RefBuf+130
FieldFmt  EQU   FieldAt+2
TeaSum    EQU   FieldFmt+1
LineAddr  EQU   TeaSum+2
FieldVal  EQU   LineAddr+2
FieldTag  EQU   FieldVal+2
FieldOff  EQU   FieldTag+1
MapEnd    EQU   FieldOff+1

; Records 128 on of the names file.
; Entry scratch below ArHigh, free
; once entry I/O has finished.

SymFile2  EQU   MapEnd

; The current drive and user can be
; those of the suspended program.

; Save only against a verified layout.
; Shift+Q followed by Y allows exit
; even after a failed write.

saveLive:
  ld a,(BpDirty)
  or a
  ret z
  call mapOkA
  jr z,.failed
  call bpSave
  ret nc

.failed:
  call say
  ISTR "BP save failed"
  scf
  ret

; Open each file under the launch user.
; Keep its FCB across the handoff visit.

openMap:
  push de
  call nameAs
  call fOpen
  pop de
  ret c

fcbTo:
  ld hl,WorkFcb  ; Copy WorkFcb to DE.
  ld bc,36
  ldir
  ret

readMap:

; Types and saved FCBs share one order.
; openMap advances DE by 36.

  ld hl,TeaExt
  ld de,TeaFile
  ld b,4

.file:
  push bc
%IF Tbug
  push de
  ld a,(hl)
  inc hl
  call ldDE
  ex (sp),hl
  ex de,hl
%ELSE
  ld a,(hl)
  inc hl
  ld c,(hl)
  inc hl
  ld b,(hl)
  inc hl
  push hl
  ld h,b
  ld l,c
%ENDIF
  call openMap
  pop hl
  pop bc
  ret c
  djnz .file
  ld de,SymFile2    ; WorkFcb holds SYM.
  call fcbTo
  call readTea
  ret c
  ld hl,SvcArena    ; TEA1 and 0100h
  call chkHead
  ret c
  ld hl,(SvcArena+6)
  inc h
  call cpEnd
  scf
  ret nz
  ld hl,(SvcArena+18)
  ld a,(SvcArena+22)
  or h
  or l
  scf
  ret nz
  ld hl,(SvcArena+20)
  ld (TeaSum),hl
  call coLoad
  ret c
  ld hl,SvcArena+6
  ld de,PjLen
  ld b,14        ; this project's?
  call compare
  scf
  ret nz
  ld hl,(LinCount)
  ld a,h         ; need a source line
  or l
  scf
  ret z

%IF Tbug
  ld (rowWant),hl
%ELSE
  ld hl,65535
  ld (LinBuf),hl
  ld hl,(LinCount)
  ld (rowWant),hl
%ENDIF
  ld hl,(RefCount)
  ld (rowWant+2),hl
  call rowInit
  ret c
  call pkSizes
  ret c
SymBuf    EQU   openMap

.build:
  ld a,$FF       ; no name record yet
%IF Tbug
  ld (LinBuf+1),a
%ENDIF
  ld (SymBuf+1),a

; Check the saved sum and every code
; and reference byte. Only plain DB/DW
; data can differ after a resume.

; After an untouched visit RAM is the
; image. The index used the row record.

  ld a,(Change)
  or a
  ld (rowCount),a
  ret z
  ld a,2
  call walkRam
  ret c
  ld hl,(TeaSum)
  jp checkSum

readTea:
  call arenaDma
  ld de,TeaFile
  ld c,20
  call bdos
  or a
  ret z
  scf
  ret

%INCLUDE "crc.asm"

; Checkpoint A of 0 to 71. DE is its
; address, HL the place of its first
; reference. Keep A and BC.

markAt:
  ld h,0
  ld l,a
  ld d,h
  ld e,l
  add hl,hl
  add hl,de
  add hl,hl
  ld de,Cks+2
  add hl,de
  call ldDE
  inc d          ; from 0100h
  ret

; Find the line containing HL. Skip
; blocks of 128 via the checkpoints,
; then walk 32 lines at a time.
; A flags, BC first reference.

lineFor:
%IF Tbug
  ld a,h
  or a
  scf
  ret z
%ELSE
  ld de,TPA
  call cpHD
  ret c
%ENDIF
  call cpEnd
  ccf
  ret c
  ld (LineAddr),hl
  ld hl,(LinCount)
  dec hl
  add hl,hl
  ld b,h         ; Last block of 128.
  ld c,0         ; First.

.block:
  ld a,b
  sub c
  jr z,.found
  srl a
  adc a,0        ; Upper midpoint.
  add a,c
  call markAt
  ld hl,(LineAddr)
  call cpHD
  jr c,.less
  ld c,a
  jr .block

.less:
  dec a
  ld b,a
  jr .block

.found:
  ld l,c
  ld h,0
  add hl,hl
  add hl,hl      ; Its first 32 lines.

; Start from the kept lines if they are
; in this block and not past HL's.

  ld de,(LinBuf)
  ld a,e
  xor l
  and $FC
  xor d
  xor h
  jr nz,.group
  push hl
  ld hl,(LineAddr)
  ld bc,(LinMark)
  sbc hl,bc
  pop hl
  jr c,.group
  ex de,hl

.group:
  call pkBlock
  ret c
%IF Tbug
  push hl
  ld hl,(LineAddr)
  ld de,(LinMark)
  sbc hl,de
  ex de,hl       ; distance to target
  ld bc,(LinMark+2)
  pop hl
%ELSE
  ld hl,(LineAddr)
  ld de,(LinMark)
  sbc hl,de
  ex de,hl       ; distance to target
  ld bc,(LinMark+2)
  ld hl,LinBuf+2
%ENDIF
  ld a,32

.scan:
  push af

; Subtract whole lines. Borrow from
; zero finds the containing line and
; leaves E at the offset within it.

  ld a,e
  sub (hl)
  jr nc,.advance
  dec d
  jp m,.done     ; distance < 8000h

.advance:
  ld e,a
  call pkRow
  pop af
  dec a
  jr nz,.scan
  ld hl,(LinBuf)
  inc hl         ; The next 32 lines.
  jr .group

.done:
  inc hl         ; flags after length
  pop af
  ld (SrcLeft),a
  ld a,(hl)
  or a
  ret

; Match only a named field of this
; instruction, at the decoded offset.
; Numeric coincidences stay numeric.

byteName:
  push hl
  push af
  ld h,0
  ld l,a
  call fldName
  jr c,.hex
  pop af
  pop hl
  ret

.hex:
%IF Tbug
  pop af         ; Byte or port number.
  pop hl
  or a           ; NC selects a byte.
  jp numOut
%ELSE
  ld a,(DecKind)
  or a           ; n, not (n): Z.
  pop hl         ; H the byte.
  ld a,h
  pop hl
  jp z,numOut    ; NC: a byte.
  jp hex2
%ENDIF

dispName:
  bit 4,b
  jr nz,.plain
  push hl
  push af
  ld (FieldAt),hl
  ld l,a
  ld h,0
  ld a,4
  call formName
  jr c,.number
  pop af
  pop hl
  inc hl
  ret

.number:
  pop af
  pop hl

.plain:
  inc hl
  cp $80
  ccf
  jp sgn

fldName:
  ld a,(DecKind)
  cp O_REL-O_N
  jr z,.rel
  cp 2
  ld a,1         ; Word
  jr nc,formName
  ld a,3         ; Byte
  jr formName

.rel:
  ld a,2

formName:
  ld (FieldFmt),a
  push bc
  call getField
  pop bc
  ret

getField:
  ld (FieldVal),hl
  call mapOkA
  scf
  ret z
  ld hl,(RefCount)
  ld a,h
  or l
  scf
  ret z          ; all operands numeric
  ld hl,(LsAt)
  call lineFor
  ret c
  scf
  ret z
  cp 16
  ccf
  ret c
%IF Tbug
  inc e
  dec e
  scf
  ret nz         ; inside a line
  push af
  ld de,(LsAt)
  ld hl,(FieldAt)
  or a
  sbc hl,de
  pop af
  ld d,a
  ld e,l

.loop:
  ld h,b
  ld l,c
  push bc
  push de
  call refAt
  pop de
  pop bc
  ret c
  ld a,e
  cp (hl)
  jr z,.match
  inc bc
  dec d
  jr nz,.loop
  scf
  ret

.match:
  inc hl
  ld a,(FieldFmt)
  ld c,a
  cp (hl)
  scf
  ret nz
  inc hl
  ld a,(hl)
  or a
  scf
  ret nz
  call ld2DE
  ex de,hl
  call cpCap
  ccf
  ret c
  call stAt
  or a
  scf
  ret z          ; not defined
  push hl
  call valAt
  ld hl,(FieldVal)
  ld a,c
  cp 3
  jr c,.word
  ld a,d
  or a
  jr z,.word
  inc a
  jr nz,.miss
  bit 7,l
  jr z,.miss
  ld h,d         ; Signed byte EQU

.word:
  call cpHD
  jr nz,.miss
  pop hl
  ld a,c
  cp 4
  ld a,'+'
  call z,putc
  jp nmPrint
%ELSE
  ld (FieldTag),a
  ld a,e
  or a
  scf
  ret nz         ; inside a line
  ld de,(LsAt)
  ld hl,(FieldAt)
  or a
  sbc hl,de
  ld a,l
  ld (FieldOff),a

.loop:
  ld h,b
  ld l,c
  push bc
  call refAt
  pop bc
  ret c
  ld a,(FieldOff)
  cp (hl)
  jr z,.match
  inc bc
  ld hl,FieldTag
  dec (hl)
  jr nz,.loop
  scf
  ret

.match:
  inc hl
  ld a,(FieldFmt)
  cp (hl)
  scf
  ret nz
  inc hl
  ld a,(hl)
  or a
  scf
  ret nz
  call ld2DE
  ex de,hl
  call cpCap
  ccf
  ret c
  call stAt
  or a
  scf
  ret z          ; not defined
  push hl
  call valAt
  ld hl,(FieldVal)
  ld a,(FieldFmt)
  cp 3
  jr c,.word
  ld a,d
  or a
  jr z,.word
  inc a
  jr nz,.miss
  bit 7,l
  jr z,.miss
  ld h,d         ; Signed byte EQU

.word:
  call cpHD
  jr nz,.miss
  pop hl
  ld a,(FieldFmt)
  cp 4
  ld a,'+'
  call z,putc
  jp nmPrint
%ENDIF

.miss:
  pop hl
  scf
  ret

emitName:
  ld b,8

.char:
  ld a,(hl)
  cp ' '
  ret z
  call putc
  inc hl
  djnz .char
  or a
  ret

; Fixed-size records and one direct
; cache per table. For symbol names
; rotate through eight records.

dirFcb    EQU   RefFile
dataFcb   EQU   LinFile
PKORIGIN  EQU   1

; The visit until the comparison.

openLive:
  ld hl,Pick
  ld a,(hl)
  sub 't'        ; 0 untouched, 1 an
  cp 2           ; edit already saved
  jr nc,.plain
  ld (hl),'T'

.plain:
  ld (Change),a
%IF Tbug
  ld de,NameFcb
  ld a,(LiveDisk)
  inc a
  ld (de),a
  inc de
  ld hl,SESSION+92
%ELSE
  ld a,(LiveDisk)
  inc a
  ld (NameFcb),a
  ld hl,SESSION+92
  ld de,NameFcb+1
%ENDIF
  ld bc,8
  ldir
  call userIn
  call readMap
  call fileEnd
  ret c
  ld a,1
  ld (MapOk),a
  ld hl,(PjSyms)
  ld a,h
  or l
%IF Tbug
  sub 1          ; Carry if no symbols.
  sbc a,a
  inc a          ; Watches need 0 or 1.
%ENDIF
  ld (SyOk),a
  jp bpLoad

; Validated project, both files open.
; Read the header once on entry.

rowInit:
  ld (rowSp),sp
  xor a
  ld (rowCount),a
%IF Tbug == 0
  ld hl,65535

%ENDIF
  ld hl,0
  ld de,dirFcb
  call rowSeek
  ld de,rowHead
  ld b,10
  call dirCopy

; Match the open project before using
; its directory.

  ld hl,rowHead
  ld de,rowWant
  ld b,4
  call compare
  jp nz,rowBad

; Both readers reject the other
; directory layout before seeking.

  ld a,(rowHead+9)
  cp PKORIGIN
  jp nz,rowBad

; Original rows precede appends.

  ld hl,(rowHead)
  ld de,9217
  sbc hl,de      ; CP cleared carry
  jp nc,rowBad
  ld hl,(rowHead)
  ld de,(rowHead+7)
  or a
  sbc hl,de
  jp c,rowBad
  ret

; Check exact file extents. X03 adds
; one header and two or four records.

pkSizes:
  ld hl,384
  xor a
  ld de,RefFile
  call pkSize
  ret c
  ld hl,(hotEnd)
  ld a,(hotEnd+2)

; At most 9216*6 + 8191*9 bytes.

  cp 2
  ccf
  ret c
  ld de,LinFile

pkSize:
  ld bc,127
  add hl,bc
  adc a,0
%IF Tbug
  ld c,a
  ld a,l
  add a,a
  ld l,h
  ld h,c
  adc hl,hl
%ELSE
  ld b,7

.round:
  srl a
  rr h
  rr l
  djnz .round
%ENDIF
  push hl
  push de
  ld c,35
  call bdos
  pop hl
  ld de,33
  add hl,de
  call ldDE
  ld a,(hl)
  pop hl
  or a
  scf
  ret nz
  call cpHD
  ret z
  scf
  ret

; Take the tables that the Editor left,
; or read their copy. SESSION+217 is 0
; while the rows or names change.
; Otherwise the word after it is the sum
; of the right tables. It judges memory
; first and then the copy. Carry when
; neither will do.

coLoad:
  ld a,(SESSION+217)
  or a
  scf
  ret z
  call .check
  ret z
  call bpFile
  inc l          ; X05 to X15
  call nameAs
  call fOpen
  ret c
  ld de,Vals
  ld b,MapBytes/128

.next:
  push bc
  push de
  call dmaAt
  ld c,20
  call fCall
  pop hl
  pop bc
  or a
  scf
  ret nz
  ld de,128
  add hl,de
  ex de,hl
  djnz .next
  call .check
  ret z
  scf
  ret

.check:
  call coSum
  ld de,(SESSION+218)
  jp cpHD        ; equal clears carry

; HL is the CRC of the tables.

%IF Tbug == 0
coSum:
  ld de,Vals
  ld hl,0
  ld a,16

.part:
  push af
  ld c,255
  call crcBytes
  pop af
  dec a
  jr nz,.part
  ret
%ENDIF

; After a run. Damaged tables come back
; from the copy. If neither will do, go
; on in Code without names.

coTest:
  call mapOkA
  jp z,showStop
  call userIn
  call coLoad
  sbc a,a
  inc a
  ld (MapOk),a
  ld (SyOk),a
  jr nz,.end
  ld (LcdView),a

.end:
  call fileEnd
  jp showStop

; HL = requested zero-based line.
; A successful call leaves its line
; and fields in rowData. A failure
; drops the cursor and returns carry.

rowAt:
  ld (rowSp),sp
  ld de,(rowHead)
%IF Tbug
  call cpHD
  jp nc,rowBad
  ld a,(rowCount)
  or a
  jr z,.seek
  ld de,(rowIndex)
  call cpHD
  jp z,rowNext   ; consecutive line

.seek:
  ld a,l
  and 127
  ld (rowSkip),a
  xor l
  ld l,a
  ld (rowIndex),hl
  ex de,hl
  ld hl,(rowHead)
  or a
  sbc hl,de      ; rows from start
  push de
  ld de,129
  call cpHD      ; C if last block
  pop de
  ld a,l
  jr c,.count
  ld a,128

.count:
  ld (rowCount),a
  push af
  ld a,e
  add a,a
  ld l,d
  ld h,0
  adc hl,hl      ; block number
  ld d,h
  ld e,l
  add hl,hl
  add hl,de      ; directory offset
  ld de,128
  add hl,de
  xor a
  ld de,dirFcb
  call rowSeek
  ld de,rowStart
  call dirCopy3
  pop af
  ld hl,hotEnd
  jr c,.end      ; last block
  ld de,rowStart+6
  call dirCopy3

; Next start must precede stream end.

  ld hl,(rowStart+6)
  ld de,(hotEnd)
  or a
  sbc hl,de
  ld a,(rowStart+8)
  ld hl,hotEnd+2
  sbc a,(hl)
  jp nc,rowBad
  ld hl,rowStart+6

.end:
  call ldDE
  ld a,(hl)
  ex de,hl
  ld de,(rowStart)
  or a
  sbc hl,de
  ld (rowLeft),hl
  ld hl,rowStart+2
  sbc a,(hl)     ; must fit 16 bits
  jp nz,rowBad
  ld a,(hl)
  ex de,hl
  ld de,dataFcb
  call rowSeek
%ELSE
  or a
  sbc hl,de
  jp nc,rowBad
  add hl,de
  ld a,(rowCount)
  or a
  jr z,.seek
  ld de,(rowIndex)
  or a
  sbc hl,de
  jp z,rowNext   ; consecutive line
  add hl,de

.seek:
  ld a,l
  and 127
  ld (rowSkip),a
  ld a,l
  and 128
  ld l,a
  ld (rowIndex),hl
  ex de,hl
  ld hl,(rowHead)
  or a
  sbc hl,de      ; rows from start
  ld a,h
  or a
  jr nz,.full
  ld a,l
  cp 129
  jr c,.count

.full:
  ld a,128

.count:
  ld (rowCount),a
  push hl
  ld a,e
  add a,a
  ld l,d
  ld h,0
  adc hl,hl      ; block number
  ld d,h
  ld e,l
  add hl,hl
  add hl,de      ; directory offset
  ld de,128
  add hl,de
  xor a
  ld de,dirFcb
  call rowSeek
  ld de,rowStart
  ld b,3
  call dirCopy
  pop hl
  ld de,129
  or a
  sbc hl,de
  ld hl,hotEnd
  jr c,.end      ; last block
  ld de,rowStart+6
  ld b,3
  call dirCopy

; Next start must precede stream end.

  ld hl,(rowStart+6)
  ld de,(hotEnd)
  or a
  sbc hl,de
  ld a,(rowStart+8)
  ld hl,hotEnd+2
  sbc a,(hl)
  jp nc,rowBad
  ld hl,rowStart+6

.end:
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld a,(hl)
  ex de,hl
  ld de,(rowStart)
  or a
  sbc hl,de
  ld (rowLeft),hl
  ld hl,rowStart+2
  sbc a,(hl)     ; must fit 16 bits
  jp nz,rowBad
  ld a,(hl)
  ex de,hl
  ld de,dataFcb
  call rowSeek
  jr rowNext

dirCopy:
  call rowByte
  ld (de),a
  inc de
  djnz dirCopy
  ret
%ENDIF

rowNext:
  ld de,rowData
  call rowGet

; Only the source writer distinguishes
; an inserted byte from an old one.

  cp 7
  jr nz,.normal
  ld a,1

.normal:
  cp 255
  jr z,.long
  and $7F
  ld c,a
  and 7
  cp 7
  jp z,rowBad
  ld (de),a
  inc de
  ld a,c
  and $30
  bit 3,c
  jr z,.flags
  inc a

.flags:
  ld (de),a
  inc de
%IF Tbug
  bit 6,c
  jr nz,.slot

.none:
  ld a,255       ; normalised NONE
  ld (de),a
  inc de
  ld (de),a
  inc de
  jr .refs

.long:
  call rowCopy2
  call rowGet
  or a
  jr z,.none
  dec a
  jr nz,rowBad

.slot:
  call rowCopy2
%ELSE
  bit 6,c
  jr z,.none
  jr .slot

.long:
  ld b,2
  call rowCopy
  call rowGet
  cp 2
  jr nc,rowBad
  or a
  jr z,.none

.slot:
  ld b,2
  call rowCopy
  jr .refs

%INCLUDE "DBPROJ2.ASM"
