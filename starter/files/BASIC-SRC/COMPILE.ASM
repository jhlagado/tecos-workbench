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
  call docFile
  ld hl,FileFCB+9
  ld de,BasType
  ld b,3
bcCheck:
  ld a,(de)
  cp (hl)
  jr nz,bcBad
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
; Read the command builder after save.
; BASC returns via BASIC on this drive.

  call blkLoad
  jp LkBuild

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
BasType:
BcTool:   DB    "BASC    COM"
BcMiss:   DB    "No BASC.COM$"
BcBas:    DB    "Save as .BAS$"
