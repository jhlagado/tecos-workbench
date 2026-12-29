PassNo    EQU   0
Part      EQU   3
%include "BIND.INC"
%include "LAYOUT.INC"
%include "VARS.INC"
  ORG PkLine
  DS 4
; Keep opening rows and pending arms
; in pairs on the editor stack. Reset
; SP on every error during collection.
BlockMax  EQU   8
frame     EQU   PkCanon+520
blkSP     EQU   frame-4
blkCount  EQU   frame-2
hasDo     EQU   frame-1
lklink:
  ld iy,frame
  ld (blkSP),sp
  xor a
  ld (blkCount),a
  ld (hasDo),a
  ld (iy+0),a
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
  jp scanRow
lkStart:
skipRow:
  ld hl,(after)
  jr blkRow
blkEof:
  ld a,(blkCount)
  or a
  jp z,finish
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
  cp (iy+0)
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
; IY is the innermost DO. Fields:
; depth, unmatched FORs, ambiguity,
; previous patch, header and test.
scanRow:
  ld (firstTok),hl
  ld bc,0
scanTok:
  ld a,(hl)
  or a
  jp z,skipRow
  cp 23
  jp z,loopTag
  cp $E3
  jp nc,lkBad
  cp $8B
  jr nz,scanElse
  inc b
  jr scanOne
scanElse:
  cp $CC
  jr nz,scanInDo
  ld a,b
  or a
  jp z,lkBad
  dec b
  jr scanOne
scanInDo:
  ld a,(iy+0)
  or a
  jr z,scanOne
  ld a,(hl)
  cp $81
  jr nz,scanNext
  inc (iy+1)
  jp z,lkBad
  jr scanOne
scanNext:
  cp $82
  jr nz,scanOne
  ld c,a
  inc hl
nextItem:
  ld a,(iy+1)
  or a
  jp z,lkBad
  dec (iy+1)
  jr nz,nextVar
  ld (iy+2),0
nextVar:
  ld a,(hl)
  dec a
  cp 2
  jr nc,scanTok
  ld a,(iy+1)
  ld (iy+2),a
  inc hl
  inc hl
  ld a,(hl)
  cp ','
  jr nz,scanTok
  inc hl
  jr nextItem
scanOne:
  ld c,(hl)
  call tokSkip
  jr scanTok

firstTok  EQU   frame+80
loopTag:
  push hl
  pop ix
  ld de,6
  add hl,de
  ld a,(ix+5)
  cp $E8
  jp nc,transfer
  push hl
  ld de,(firstTok)
  push ix
  pop hl
  call pCmpPair
  jp nz,lkBad
  pop hl
  ld a,(hl)
  or a
  jr z,plain
  sub $E6
  cp 2
  jp nc,lkBad
  inc hl
  ld a,(hl)
  or a
  jp z,lkBad
testEnd:
  ld a,(hl)
  cp ':'
  jp z,lkBad
  cp $8F
  jp z,lkBad
  cp $E3
  jp nc,lkBad
  call tokSkip
  ld a,(hl)
  or a
  jr nz,testEnd
  inc a
plain:
  ld b,a
  ld a,(ix+5)
  cp $E5
  jp z,closeDo
  ld a,(blkCount)
  cp BlockMax
  jp z,lkBad
  inc a
  ld (blkCount),a
  ld (hasDo),a
  ld de,8
  add iy,de
  ld (iy+0),a
  ld (iy+7),b
  xor a
  ld (iy+1),a
  ld (iy+2),a
  ld (iy+3),a
  ld (iy+4),a
  ld de,(current)
  ld (iy+5),e
  ld (iy+6),d
  push de
  push ix
  call chain
  jp skipRow
transfer:
  ld a,c
  or a
  jr z,valid
  cp ':'
  jr z,valid
  cp $CC
  jr z,valid
  cp $A7
  jp nz,lkBad
valid:
  call safe
  inc hl
  ld a,(hl)
  or a
  jr z,addJump
  cp ':'
  jr z,addJump
  cp $CC
  jp nz,lkBad
addJump:
  ld c,$E4
  call chain
  jp scanTok
safe:
  ld a,(iy+0)
  or a
  jp z,lkBad
  ; A named NEXT can pop several FORs.
  ; Check ambiguous counts at run time.
  ld a,(iy+2)
  or a
  ret nz
  ld a,(iy+1)
  or a
  ret z
  jp lkBad
chain:
  ld e,(iy+3)
  ld d,(iy+4)
  ld (ix+3),e
  ld (ix+4),d
  push ix
  pop de
  ld (iy+3),e
  ld (iy+4),d
  ret
closeDo:
  call safe
  ld a,(blkCount)
  cp (iy+0)
  jp nz,lkBad
  ld a,(iy+7)
  and b
  jp nz,lkBad
  call chain
  ld de,(current)
  ld c,(iy+5)
  ld b,(iy+6)
patchDo:
  ld l,(ix+3)
  ld h,(ix+4)
  ld (ix+1),c
  ld (ix+2),b
  ld (ix+3),e
  ld (ix+4),d
  push hl
  pop ix
  ld a,h
  or l
  jr nz,patchDo
  ld de,-8
  add iy,de
  jp blkPop
; Position independent. DE points to
; the pair of linked source headers.
rtDo:
  push de
  pop iy
  ld ix,(RT_CTX+6)
guard:
  call more
  jr z,goDo
  ld a,(ix+0)
  or a
  jr z,goDo
  ld l,(ix+3)
  ld h,(ix+4)
  ld e,(iy+0)
  ld d,(iy+1)
  or a
  sbc hl,de
  jr c,outside
  add hl,de
  ld e,(iy+2)
  ld d,(iy+3)
  or a
  sbc hl,de
  jp c,synErr
outside:
  call past
  jr guard
goDo:
  ld a,(iy+4)
  cp $E8
  jr nc,leave
  ld a,(iy+5)
  or a
  jr z,repeat
  push iy
  ld de,6
  push iy
  pop hl
  add hl,de
  call ifValue
  ld b,a
  ld a,(hl)
  or a
  jp nz,synErr
  pop iy
  ld a,b
  or a
  jr z,bool
  ld a,1
bool:
  xor (iy+5)
  cp $E7
  jr z,repeat
  ld a,(iy+4)
  cp $E5
  jp z,nextLine
  ld a,$E8
leave:
  ld l,(iy+2)
  ld h,(iy+3)
  cp $E8
  call z,rowAfter
  jp runLine
repeat:
  ld a,(iy+4)
  cp $E4
  jp z,nextLine
  ld l,(iy+0)
  ld h,(iy+1)
  jp runLine
rtEnd:
finish:
  ld hl,(MemTop)
  ld a,(hasDo)
  or a
  ret z
  ld bc,rtEnd-rtDo
  sbc hl,bc
  ld de,(Clip)
  call pCmpPair
  jp c,pNoMem
  push hl
  ex de,hl
  ld hl,rtDo
  ldir
  pop hl
  xor a
  ret

  DS FlowLen-($-PkLine)
  DB "END"
