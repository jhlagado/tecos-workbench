Part      EQU   3
%include "BIND.INC"
%include "LAYOUT.INC"
%include "VARS.INC"
  ORG PkCanon
  DS 4
pakEntry:
  jp blkPack
bldEntry:
  jp bcChain
blkPack:
  ld a,(PkLimit)
  cp $E4
  jp nc,doPack
  ld hl,(PkBody)
  inc hl
  inc hl
  call pCmpPair
  ret nc
  ld a,(PkLimit)
  cp $E3
  ld a,(hl)
  jr nz,bOther
  cp $E3
  jp nz,pkRaw
  jr bArm
bOther:
  cp $8B
  jr z,bIf
  cp $CC
  jr z,bElse
  cp $80
  ret nz
  inc hl
  call pCmpPair
  ret nc
  ld a,(hl)
  dec hl
  cp $8B
  ret nz
  ld a,22
  ld c,2
  jr bOnly
bElse:
  ld a,21
  ld c,1
bOnly:
  push hl
  ld b,0
  add hl,bc
  sbc hl,de
  pop hl
  jp nz,pkRaw
  jr bInsert
bArm:
  ld (hl),$8B
  ld a,20
  jr bThen
bIf:
  ld a,19
bThen:
  push af
  push hl
  inc hl
  jr bMore
bScan:
  ld a,(hl)
  cp $A7
  jr z,bFound
  cp ':'
  jr z,bMiss
  cp $8F
  jr z,bMiss
  call tokSkip
bMore:
  call pCmpPair
  jr c,bScan
bMiss:
  pop hl
  pop af
  cp 19
  ret z
  jp pkRaw
bFound:
  inc hl
  or a
  sbc hl,de
  jr nz,bMiss
  pop hl
  pop af
bInsert:
  push af
  push hl
  ex de,hl
  call pDiffBC
  add hl,de
  dec hl
  push hl
  ld de,6
  add hl,de
  push hl
  inc hl
  call pkBound
  pop de
  pop hl
  push de
  dec de
  lddr
  pop de
  pop hl
  pop af
  ld (hl),a
  ret
; Scan actual tokens only. A transfer
; owns the DO which follows it.
doPack:
  ld hl,(PkBody)
  inc hl
  inc hl
dpMore:
  call pCmpPair
  ret nc
  ld a,(hl)
  cp $8F
  ret z
  cp $E3
  jp z,pkRaw
  cp $E4
  jr c,dpNext
  cp $E6
  jr c,dpHead
  cp $E8
  jp c,pkRaw
  push hl
  inc hl
  call pCmpPair
  jp nc,pkRaw
  ld a,(hl)
  cp $E4
  jp nz,pkRaw
  pop hl
  ld a,23
  call bInsert
  ld bc,7
  add hl,bc
  jr dpMore
dpHead:
  push hl
  ld bc,(PkBody)
  inc bc
  inc bc
  or a
  sbc hl,bc
  jp nz,pkRaw
  pop hl
  ld a,23
  jp bInsert
dpNext:
  call tokSkip
  jr dpMore
bcChain:
; The compiler writes on a clear screen.
; An error from here draws the page again.
  call edWipe
  ld de,Making
  call edMsg
  ld de,DocName
  call edMsg
  call pFresh
  call bcHash
  push hl

; The compiler is on the tool's drive. DMA
; is back at 0080h.

  ld de,$80
  ld a,(LdDrive)
  add a,'A'-1
  ld (de),a
  inc de
  ld a,':'
  ld (de),a
  inc de
  ld hl,Builder
bcName:
  ld a,(hl)
  cp '$'
  jr z,bcTail
  ld (de),a
  inc hl
  inc de
  jr bcName
bcTail:
  ld a,32
  ld (de),a
  inc de
  ld a,'/'
  ld (de),a
  inc de
  ld hl,(Cursor)
  ld bc,(Win)
  or a
  sbc hl,bc
  call bcWord
  pop hl
  call bcWord
  xor a
  ld (de),a
  ld c,47
  call 5
  jp ioError

; Encode a word as four letters A..P.
; HL is the value, DE the destination.

bcWord:
  ld b,4
bcNib:
  xor a
  ld c,4
bcBit:
  add hl,hl
  rla
  dec c
  jr nz,bcBit
  add a,'A'
  ld (de),a
  inc de
  djnz bcNib
  ret

Making:   DB    "Build $"
; The file named at the start. A name
; with no file is a new program. The
; load reports a pattern or an error.
edFirst:
  ld hl,$5D
  ld bc,11
  ld a,'?'
  cpir
  jp z,edLoad
  call ioFind
  jp nz,edLoad
  ld a,h         ; BDOS error class
  or a
  jp nz,edLoad
  ld a,3
  ld (Noted),a
  jp pNamed

; Recognise /C before reading any rows.
; A compiler return has a longer tail.
edBootC:
  ld a,c
  or a
  ret z
  ld a,(hl)
  call upper
  cp 'C'
  ret nz
  push hl
  push bc
impSpace:
  dec c
  jr z,impHit
  inc hl
  ld a,(hl)
  cp 33
  jr c,impSpace
  pop bc
  pop hl
  ret
impHit:
  pop bc
  pop hl
  pop af         ; leave cold start
  ld a,32
  ld (DocName+8),a
  ld a,1
  ld (KwMode),a
  ld a,($5D)
  cp 32
  jr nz,edImport
  ld hl,Classic
  inc (hl)
  jp edShow
edImport:
  ld hl,edShow
  push hl
  jp edLoad      ; LINK can be reused

linkEnd:
%IF PassNo
Exports:
  DB "LinkLen EQU ",0
  DW linkEnd-PkCanon
  DB "LkBase EQU ",0
  DW PkCanon
  DB "LkFirst EQU ",0
  DW edFirst
  DB "LkMode EQU ",0
  DW edBootC
  DB "LkPack EQU ",0
  DW pakEntry
  DB "LkBuild EQU ",0
  DW bldEntry
  DW $-Exports
  DB $FF
%ELSE
  DB "END"
%ENDIF
