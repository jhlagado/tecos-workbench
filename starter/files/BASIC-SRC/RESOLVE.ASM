; Link validated packed rows. HL points
; at the first lkheader. Return A zero
; only on success. On error HL points
; to the offending editor row.
; PkCanon holds the two-page index
; before the optional matcher runs.
; All main registers change.


lklink:
  ld hl,0
  ld (pending),hl
  xor a
  ld (pageNo),a
  ld (blkSeen+1),a

; Collect unresolved operands once.
; Each disposable address contains the
; next address field. The last is zero.
; Symbol words are never overwritten.

  ld hl,(Win)
collect:
  call lkheader
  jp z,walkEnd
  ld a,d
  inc a          ; raw row is high FF
  jr nz,lkStart
  ld a,e
  cp $FE         ; name > 16 chars
  ld a,4
  jp z,fault
rawText:
  ld de,(after)
rawLoop:
  call pCmpPair
  jr z,collect
  ld a,(hl)
  inc hl
  cp 32
  jr z,rawLoop
  cp 9
  jr z,rawLoop
lkBad:
  ld a,1         ; unfinished line
  jp fault

lkEnd:
  inc hl
lkStart:
  ld b,0         ; no computed ON list
token:
  ld c,0
lkToken:
  ld a,(hl)
  or a
  jr z,skipRow
  cp ':'
  jr z,lkEnd
  cp $CC         ; ELSE
  jr z,lkEnd
  ld a,c
  cp $FA         ; follows a named target
  ld a,(hl)
  jr nz,lkOrd
  cp $8F         ; REM
  jr z,skipRow
  cp ','
  jr nz,lkBad
  ld a,b
  or a
  jr z,lkBad
  inc hl
  jr token
lkOrd:
  sub 19
  cp 5
  jr nc,lkOther
  ld (blkSeen),hl
lkOther:
  ld a,(hl)
  cp $91         ; ON
  jr nz,lkCheck
  inc hl
  ld a,(hl)
  cp $D3         ; ERROR
  jr z,token
  cp $E1         ; CHANGE
  jr z,token
  inc b
  jr token
lkCheck:
  call isRef
  jr z,lkRef
  call tokSkip   ; REM stops at the end
  jr token

skipRow:
  ld hl,(after)
  jr collect

; 0D, 10 and 11 hex are references. Past
; the BASIC number is the address field.

lkRef:
  inc hl
  inc hl
  ld c,(hl)
  inc hl
  ld de,(pending)
  ld (pending),hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl
  jr lkToken

; Index definitions one high byte at
; a time. Skip gaps between pages.
; Visit even unreferenced definitions.

walkEnd:
begin:
  ld a,$FA       ; labels follow numbers
  ld (nextPage),a
  call clrMap
  ld hl,(Win)
indexRow:
  call lkheader
  jr z,resolve
  ld a,(pageNo)
  cp $FA
  jr nz,indexNum
  inc d
  jr z,other     ; raw row
  ld a,(hl)
  cp 18
  jr nz,other
  inc hl
  inc hl
  ld e,(hl)
  jr insert
indexNum:
  cp d
  jr z,insert
  jr nc,other
  ld a,(nextPage)
  cp d
  jr c,other
  ld a,d
  ld (nextPage),a
other:
  ld hl,(after)
  jr indexRow

insert:
  call slot
  ld a,(hl)
  inc hl
  or (hl)
  jr nz,dupLine
  ld de,(current)
  ld (hl),d
  dec hl
  ld (hl),e
  jr other
dupLine:
  ld a,2
fault:
  ld hl,(current)
  ret

; DE has the label. HL returns a slot.

slot:
  ld d,0
  ld hl,PkCanon
  add hl,de
  add hl,de
  ret

; HL points to the previous lklink.
; Keep references for later pages.
; Splice matches out before caching
; the lkheader in their address field.

resolve:
  ld hl,pending
follow:
  ld e,(hl)
  inc hl
  ld d,(hl)
  dec hl
  ld a,d
  or e
  jr z,lkMore
  ex de,hl       ; HL at address field
  dec hl
  ld a,(pageNo)
  cp (hl)
  inc hl
  jr nz,follow
  push de        ; previous lklink
  push hl        ; current lklink
  dec hl
  dec hl
  ld e,(hl)
  call slot
  ld c,(hl)
  inc hl
  ld b,(hl)
  pop hl
  pop de
  ld a,b
  or c
  jr z,follow    ; absent, retain
  ld a,(hl)
  ld (de),a
  ld (hl),c
  inc hl
  inc de
  ld a,(hl)
  ld (de),a
  ld (hl),b
  dec de
  ex de,hl
  jr follow

lkMore:
  ld a,(pageNo)
  cp $FA
  jr z,lkFin
  ld a,(nextPage)
  ld (pageNo),a
  jp begin
lkFin:
  ld hl,(pending)
  ld a,h
  or l
  jr z,blkRun

; The list is in reverse source order.
; Locate the first missing reference.

lastLink:
  ld e,(hl)
  inc hl
  ld d,(hl)
  dec hl
  ld a,d
  or e
  jr z,locate
  ex de,hl
  jr lastLink
locate:
  ld (pending),hl
  ld hl,(Win)
findRow:
  call lkheader
  ld hl,(after)
  ld de,(pending)
  call pCmpPair
  jr c,findRow
  ld a,3         ; undefined label
  jr fault

; HL at lkheader. Return Z at EOF, else
; DE = number, HL at body, NZ.
; An extended length is relative to
; its low byte, two past the lkheader.

lkheader:
  ld (current),hl
  ld e,(hl)
  ld d,0
  ld a,e
  or a
  jr nz,gotSize
  inc hl
  ld d,(hl)
  ld a,d
  or a
  ret z
  inc hl
  ld e,(hl)
gotSize:
  push hl
  add hl,de
  ld (after),hl
  pop hl
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ret

blkSeen   EQU   PkLine
blkRun:
  ld hl,(MemTop)
  ld a,(blkSeen+1)
  or a
  ret z
  ld hl,flPart
  call blkReadF
  jp PkLine+4
flPart:   DB    FlowRec>>7,FlowRec&127,FlowLen/128
          DW    PkLine
; The scanner can request the module
; during Open. Preserve the FCB and
; record above the four loaded records.
; Restore default DMA even on failure.
; DE is the scanner output pointer.
blkLoad:
  ld hl,lkPart
blkReadF:
  call loadPart
  jp c,edIoErr
  ret
blkTry:
  ld hl,lkPart
loadPart:
  push de
  push hl
  ld hl,$5C
  ld de,PkCanon+512
  ld bc,164
  ldir
  pop hl
  call ldTry
  push af
  ld de,$80
  call ioDma
  ld hl,PkCanon+512
  ld de,$5C
  ld bc,164
  ldir
  pop af
  pop de
  ret
lkPart:   DB    LinkRec>>7,LinkRec&127,LinkCnt
          DW    PkCanon
