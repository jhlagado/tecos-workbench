; F9 saves as Ctrl-S does, but leaves the
; file of an unchanged program alone. Only
; chain names the editor can parse back as
; one BAS file.

bcLaunch:
  ld hl,BcTool
  ld de,FileFCB+1
  ld bc,11
  ldir
  ld a,(LdDrive)
  ld (FileFCB),a
  call ioFind
  ld de,BcMiss
  jp z,edError
  ld a,(DocName+1)
  sub 'n'        ; untitled: a new file
  sub 1
  sbc a,a
  ld hl,Dirty
  or (hl)
  push af        ; Z if unchanged
  call nz,docFile
  pop af
  push af
  call z,docFcb
  ld hl,FileFCB+9
  ld de,BasType
  ld b,3
bcCheck:
  ld a,(de)
  cp (hl)
  jp nz,bcBad
  inc hl
  inc de
  djnz bcCheck
  pop af
  jr nz,bcSave

; A new named buffer is clean until
; edited. Only a missing file needs
; saving. H reports a disk error.
  call ioFind
  jr nz,bcBuild
  ld a,h
  or a
  jp nz,ioError
bcSave:
  call saveDoc
bcBuild:

; The compiler writes on a clear screen.
; An error from here draws the page again.
  ld de,Clear
  call edMsg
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

; The compiler's CRC of the document's
; file, with its ^Z if it has one. At the
; end of the last record Offset is 128.
; A file that is left alone can have other
; line ends than a save writes.

bcHash:
  call ioRead
  ld hl,$FFFF

bcSumCh:
  push hl
  call ioGet
  pop hl
  cp 26
  jr z,bcSumEnd
  call bcByte
  jr bcSumCh

bcSumEnd:
  ld a,(Offset)
  rla
  ret c
  ld a,26

bcByte:
  xor h
  ld h,a
  ld b,8
bcLoop:
  add hl,hl
  jr nc,bcShift
  ld a,h
  xor $10
  ld h,a
  ld a,l
  xor $21
  ld l,a
bcShift:
  djnz bcLoop
  ret

bcBad:
  ld de,BcBas
  jp edError
BcTool:   DB    "BASC    COM"
BcMiss:   DB    "No BASC.COM$"
BcBas:    DB    "Save as .BAS$"
Making:   DB    "Build $"
