.none:
  ld a,255       ; normalised NONE
  ld (de),a
  inc de
  ld (de),a
  inc de
%ENDIF

.refs:
  ld a,(rowData+1)
  and 15
  jr z,rowReady
  ld b,a

.field:
  push bc
  call rowGet
  cp 255
  jr z,.literal
  cp $F0
  jr nc,rowBad
  ld c,a
  and 15
  ld (de),a
  inc de
%IF Tbug
  xor c
  rrca
  rrca
  rrca
  rrca
%ELSE
  ld a,c
  rrca
  rrca
  rrca
  rrca
  and 15
%ENDIF
  ld (de),a
  inc de
  xor a
  ld (de),a
  inc de
  inc a
  ld (de),a
  inc de
%IF Tbug
  call rowCopy2
%ELSE
  ld b,2
  call rowCopy
%ENDIF
  xor a
  ld (de),a
  inc de
  ld (de),a
  inc de
  jr .more

.literal:
  ld b,8
  call rowCopy

.more:
  pop bc
  djnz .field

rowReady:
  ld hl,(rowIndex)
  inc hl
  ld (rowIndex),hl
  ld hl,rowCount
  dec (hl)
  jr nz,.more
  ld hl,(rowLeft)
  ld a,h
  or l
  jr nz,rowBad

.more:
  ld hl,rowSkip
  ld a,(hl)
  or a
  ret z
  dec (hl)
  jp rowNext

; The files are in doubt, so FFh. The
; next E walks every row. A state of 0
; stays, for its sum is an old one.

noIndex:
  ld a,(SESSION+217)
  and 1
  neg
  ld (SESSION+217),a
  ret

; A failed read retires the index.

rowLost:
  call noIndex

rowBad:
  xor a
  ld (rowCount),a
  ld sp,(rowSp)
  scf
  ret

%IF Tbug
rowCopy2:
  ld b,2
%ENDIF
rowCopy:
  call rowGet
  ld (de),a
  inc de
  djnz rowCopy
  ret
%IF Tbug

dirCopy3:
  ld b,3
dirCopy:
  call rowByte
  ld (de),a
  inc de
  djnz dirCopy
  ret
%ENDIF

; A:HL byte offset, DE opened FCB.
; Rotate the low offset bit of each
; higher byte into the record number.

rowSeek:
  ld (rowFile),de
  ld c,a
  ld a,l
  and 127
  ld (rowPos),a
  ld a,l
  add a,a
  ld l,h
  ld h,c
  adc hl,hl
  sbc a,a
  and 1
  ex de,hl
  ld bc,33
  add hl,bc
%IF Tbug
  call stDE
%ELSE
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
%ENDIF
  ld (hl),a
  xor a
  ld (rowAvail),a
  ret

rowGet:
  ld hl,(rowLeft)
  ld a,h
  or l
  jr z,rowBad
  dec hl
  ld (rowLeft),hl

; Keep BC, DE and HL across refills.

rowByte:
  push hl
  ld a,(rowAvail)
  or a
  jr nz,.take
  push bc
  push de
%IF Tbug
  ld hl,rowBuf
  ld de,(rowFile)
  call rdRec
  jr nz,rowLost
  ld hl,(rowFile)
  ld de,33
  add hl,de
  inc (hl)
  jr nz,.filled
  inc hl
  inc (hl)

.filled:
  ld hl,rowPos
  ld c,(hl)
  ld (hl),0
  ld a,128
  sub c
  inc hl
  ld (hl),a
  ld a,c
  pop de
  pop bc
  ld hl,rowBuf
  call addA
  ld (rowPtr),hl
%ELSE
  call mapUser
  ld de,rowBuf
  call dmaAt
  ld de,(rowFile)
  ld c,33
  call bdos
  push af
  call mapOkA
  call nz,fileEnd
  pop af
  or a
  jr nz,rowLost
  ld hl,(rowFile)
  ld de,33
  add hl,de
  inc (hl)
  jr nz,.filled
  inc hl
  inc (hl)

.filled:
  pop de
  pop bc
  ld a,(rowPos)
  ld hl,rowBuf
  add a,l
  ld l,a
  jr nc,.ptr
  inc h

.ptr:
  ld (rowPtr),hl
  ld a,(rowPos)
  neg
  add a,128
  ld (rowAvail),a
  xor a
  ld (rowPos),a
%ENDIF

.take:
  ld hl,rowAvail
  dec (hl)
  ld hl,(rowPtr)
  ld a,(hl)
  inc hl
  ld (rowPtr),hl
  pop hl
  ret

rowHead   EQU   MapWork+0
hotEnd    EQU   rowHead+4
rowWant   EQU   MapWork+10
rowStart  EQU   MapWork+14
rowIndex  EQU   MapWork+23
rowSkip   EQU   MapWork+25
rowLeft   EQU   MapWork+26
rowSp     EQU   MapWork+28
rowFile   EQU   MapWork+30
rowPtr    EQU   MapWork+32
rowCount  EQU   MapWork+34
rowPos    EQU   MapWork+35
rowAvail  EQU   MapWork+36
rowBuf    EQU   RefBuf+2

linAt:
  ld b,5
  call recOf
  push af
  call pkBlock
  jp recAt

; HL counts blocks of 32 lines. Return
; its lines, with LinMark their address
; and first reference. Each pass reads
; one block, from the last one read or
; from the checkpoint before HL.

pkBlock:
  ld de,(LinBuf)
  call cpHD
  jr z,.hit
  push hl
  jr c,.mark     ; Before kept lines.
  ld a,e
  xor l
  and $FC
  xor d
  xor h
  jr nz,.mark    ; Another 128 lines.
  inc de
  push de
  ld a,32
  call pkSum     ; Where they end.
  pop hl
  jr .load

.mark:
  ld a,l
  and $FC
  ld l,a
  push hl
  srl h
  rra
  srl a          ; 128 lines each
  call markAt
  ld c,(hl)
  inc hl
  ld b,(hl)
  pop hl

.load:
  ld (LinMark),de
  ld (LinMark+2),bc
  ld (LinBuf),hl
  call pkFirst
  ld de,LinBuf+2

.next:
  push de
  call rowAt
  pop de
  jr c,.bad
  ld hl,rowData
  ld bc,4
  ldir
  ld hl,(rowIndex)
  ld a,l
  and 31
  jr z,.end
  ld a,(rowCount)
  or a
  jr nz,.next    ; More lines.

.end:
  pop hl
  jr pkBlock

.hit:
  ld hl,LinBuf+2
  ret

.bad:
  ld a,$FF       ; Keep no lines.
  ld (LinBuf+1),a
  pop hl
  ret

pkFirst:
  ld b,5

.loop:
  add hl,hl
  djnz .loop
  ret

; HL field index within the current
; checkpoint. Find its owning row.

refAt:
  call cpRef
  ccf
  ret c
  ld de,(LinMark+2)
  or a
  sbc hl,de
  ret c
  push hl
  ld hl,(LinBuf)
  call pkFirst
  ld b,h
  ld c,l
  pop hl
  ld de,LinBuf+3

.loop:
  ld a,(de)
  and 15
  push de
  ld d,0
  ld e,a
  or a
  sbc hl,de
  jr c,.hit
  pop de
  inc de
  inc de
  inc de
  inc de
  inc bc
  ld a,c
  and 31
  jr nz,.loop
  scf
  ret

.hit:
  add hl,de
  pop de
  add hl,hl
  add hl,hl
  add hl,hl
  ld de,rowData+4
  add hl,de
  push hl
  ld h,b
  ld l,c
  call rowAt
  pop hl
  ret

nmAt:
  call cpCap
  ccf
  ret c
  ld b,3
  call recOf

; HL record, A byte offset. Each FCB
; keeps one extent: records 128 on
; read through SymFile2. Invalid tags
; are FFFF so the low byte alone
; selects the cache line.

nmRec:
  ld bc,SymBuf
  ld de,SymFile
  bit 7,l        ; Records 128 on.
  jr z,itemAt
  ld de,SymFile2

itemAt:
  push af
  call cached

recAt:
  pop bc
  ret c
  ld a,b
  call addA
  or a
  ret

; HL record, DE FCB, BC tag. The two
; tag bytes are followed by the data.
; Return HL at the record or carry.
; A miss while drawing temporarily
; takes the launch user and our DMA.

cached:

; BC must point to the high tag on
; either miss. Keep DE for the FCB.

  ld a,(bc)
  inc bc
  cp l
  jr nz,.miss
  ld a,(bc)
  cp h
  jr nz,.miss
  ld h,b
  ld l,c
  inc hl
  ret

.miss:
  push bc
  push hl
  push de
  ex de,hl
  ld a,33
  call addA
  call stDE
  ld (hl),0
%IF Tbug
  ld h,b
  ld l,c
  inc hl
  pop de
  call rdRec
%ELSE
  push bc
  call mapUser
  pop de
  inc de
  call dmaAt
  pop de
  ld c,33
  call bdos
  or a
  push af
  call mapOkA
  call nz,fileEnd
  pop af
%ENDIF
  pop de
  pop hl
  jr nz,.fail
  ld (hl),d
  dec hl
  ld (hl),e
  inc hl
  inc hl
  ret

.fail:
  ld a,$FF
  ld (hl),a
  dec hl
  ld (hl),a
  call noIndex
  scf
  ret
%IF Tbug

; Read random record from FCB DE into
; DMA HL. Return Z when ok.

rdRec:
  push de
  push hl
  call mapUser
  pop de
  call dmaAt
  pop de
  ld c,33
  call bdos
  push af
  call mapOkA
  call nz,fileEnd
  pop af
  or a
  ret
%ENDIF

; NAME.LBP keeps the breakpoints. Bind
; to the exact length and line map. Also
; check the record itself.

bpFile:
  ld a,'X'
  ld hl,(TeaExt+1)
  ld h,'5'
  ret

%IF Tbug == 0
bpSum:
  ld de,SvcArena
  ld hl,0
  ld c,22
  jp crcBytes
%ENDIF

bpCheck:
  ld hl,(SvcArena)
  ld de,BPMAGIC
  call cpHD
  ret nz
  call bpSum
  ld de,(SvcArena+22)
  jp cpHD

; Refuse to replace an unrelated file
; or a damaged record.

bpSize:
  ld c,35
  call fCall
  ld hl,(WorkFcb+33)
  dec hl
  ld a,(WorkFcb+35)
  or h
  or l
  ret z
  scf
  ret

bpOwner:
  ld c,20
  call fCall
  or a
  scf
  ret nz
  call bpCheck
  scf
  ret nz
  call bpFile
  call nameAs
  jp fOpen
