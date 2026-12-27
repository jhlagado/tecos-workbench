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

; NAME.LBP keeps the breakpoints. Bind
; to the exact length and line map. Also
; check the record itself.

bpFile:
  ld a,'X'
  ld hl,(TeaExt+1)
  ld h,'5'
  ret

bpSum:
  ld de,SvcArena
  ld hl,0
  ld c,22
  jp crcBytes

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