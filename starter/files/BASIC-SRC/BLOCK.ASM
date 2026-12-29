Part      EQU   3
%include "BIND.INC"
%include "LAYOUT.INC"
%include "VARS.INC"
  ORG PkCanon
  DS 4
runEntry:
  jp lklink
pakEntry:
  jp blkPack
bldEntry:
  jp bcChain
; Keep opening rows and pending arms
; in pairs on the editor stack. Reset
; SP on every error during collection.
BlockMax  EQU   8
blkSP     EQU   PkLine
blkCount  EQU   PkLine+2
lklink:
  ld (blkSP),sp
  xor a
  ld (blkCount),a
  ld hl,(Win)
blkRow:
  call lkheader
  jr z,blkEof
  inc d
  jr z,skipRow
  ld a,(hl)
  sub 19
  cp 4
  jr c,blkLink
lkStart:
skipRow:
  ld hl,(after)
  jr blkRow
blkEof:
  ld a,(blkCount)
  or a
  ret z
  pop de
  pop hl
  jr blkFail
lkBad:
  ld hl,(current)
blkFail:
  ld sp,(blkSP)
  ld a,1
  ret
blkBad:
  jp lkBad
blkLink:
  ld b,a
  ld a,(blkCount)
  dec b
  jp m,blkOpen
  or a
  jr z,blkBad
  pop de
  push hl
  ex de,hl
  ld de,(current)
  ld a,(hl)
  cp 21
  jr nz,blkPatch
  ld a,b
  cp 2
  jr nz,blkBad
  jr blkEnd
blkPatch:
  inc hl
  ld (hl),e
  inc hl
  ld (hl),d
  dec hl
  dec hl
  ld a,b
  cp 2
  jr z,blkEnd
  ex de,hl
  pop hl
  push hl
  inc hl
  inc hl
  inc hl
  ld (hl),e
  inc hl
  ld (hl),d
  pop hl
  push hl
  jp lkStart
blkEnd:
  ld de,(after)
blkFix:
  ld a,(hl)
  cp 19
  jr z,blkPop
  inc hl
  inc hl
  inc hl
  ld c,(hl)
  ld (hl),e
  inc hl
  ld b,(hl)
  ld (hl),d
  ld h,b
  ld l,c
  jr blkFix
blkPop:
  pop de
  pop de
  ld hl,blkCount
  dec (hl)
  jp skipRow
blkOpen:
  cp BlockMax
  jr z,blkBad
  inc a
  ld (blkCount),a
  ld de,(current)
  push de
  push hl
  jp lkStart
blkPack:
  ld hl,(PkBody)
  inc hl
  inc hl
  call pCmpPair
  ret nc
  ld a,(hl)
  cp $8B
  jr z,bIf
  cp $E3
  jr z,bArm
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
  DB "LkRun EQU ",0
  DW runEntry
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