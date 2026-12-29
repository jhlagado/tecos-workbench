; SYSTEM clipboard. CbFcb (36 bytes)
; and CbDma (128) belong to the caller.
; BDOS returns disk errors in H.
; SH_SYS is the one-based FCB drive
; in the shell handoff (shell.inc).

CbSys     EQU   $BE51
CbName:   DB    "CLIP    TXT"
CbNew:    DB    "CLIP_NEWTMP"
CbOld:    DB    "CLIP_OLDTMP"

; The caller also provides three
; bytes CbHad, CbPos and CbCr. They
; survive a change of editor overlay.

; Initialise the FCB from name HL.

cbInit:
  ld a,(CbSys)
  ld (CbFcb),a
  ld de,CbFcb+1
  ld bc,11
  ldir
  xor a
  ld b,24

.clear:
  ld (de),a
  inc de
  djnz .clear
  ret

cbDo:
  ld de,CbFcb

cbDos:
  push ix
  push iy
  call 5
  pop iy
  pop ix
  cp $FF
  ccf            ; CY on FF
  ret

; Search all extents. CY on error,
; NZ if found. A split rename can
; leave only later extents.

cbFind:
  call cbInit
  ld a,'?'
  ld (CbFcb+12),a
  ld c,17
  call cbDo
  jr c,.missing
  rrca
  rrca
  rrca           ; index times 32
  ld e,a
  ld d,0
  ld hl,CbDma+9
  add hl,de
  or 1
  ret

.missing:
  ld a,h
  or a
  ret z
  scf
  ret

; Refuse both reads and writes until
; any interrupted swap is resolved.

cbDmaSet:
  ld de,CbDma
  ld c,26
  jp cbDos

cbCheck:
  call cbDmaSet
  ld hl,CbNew
  call cbFind
  jr nz,.stop
  ld hl,CbOld
  call cbFind
  ret z

.stop:
  scf
  ret

cbStart:
  call cbCheck
  ret c
  ld hl,CbName
  call cbFind
  ret c
  jr z,.ready
  bit 7,(hl)     ; read-only clipboard
  scf
  ret nz

.ready:
  ld (CbHad),a
  ld hl,CbNew
  call cbInit
  ld (CbPos),a
  ld c,22
  jp cbDo

; Write A, preserving HL and BC.

cbEnd:
  ld a,13
  call cbPut
  ret c
  ld a,10

cbPut:
  push hl
  push bc
  ld hl,CbPos
  ld e,(hl)
  ld d,0
  inc (hl)
  bit 7,(hl)
  ld hl,CbDma
  add hl,de
  ld (hl),a
  jr z,.done
  xor a
  ld (CbPos),a
  call cbDmaSet
  ld c,21
  call cbDo
  neg            ; CY on any error

.done:
  pop bc
  pop hl
  ret

; Close and flush before touching the
; old text. Keep both names after a
; failed rename, even on first copy.

cbFinish:
  ld a,26
  call cbPut
  jr c,cbAbort
  ld a,(CbPos)
  or a
  jr nz,cbFinish
  ld c,16
  call cbDo
  jr c,cbDrop
  call cbFlush
  jr c,cbDrop
  ld a,(CbHad)
  or a
  jr z,.install
  ld hl,CbName
  ld de,CbOld
  call cbRename
  ret c

.install:
  ld hl,CbNew
  ld de,CbName
  call cbRename
  ret c
  ld a,(CbHad)
  or a
  ret z
  ld hl,CbOld
  call cbInit
  ld c,19
  call cbDo
  ret c
  jr cbFlush

cbRename:
  push de
  call cbInit
  pop hl
  ld de,CbFcb+17
  ld bc,11
  ldir
  ld c,23
  call cbDo
  ret c

cbFlush:
  ld e,0
  ld c,48
  call cbDos
  neg
  ret

cbAbort:
  ld c,16
  call cbDo

cbDrop:
  ld hl,CbNew
  call cbInit
  ld c,19
  call cbDo
  scf
  ret

cbOpen:
  call cbCheck
  ret c
  ld hl,CbName
  call cbInit
  ld (CbCr),a
  ld a,128
  ld (CbPos),a
  ld c,15
  jp cbDo

; One printable byte, TAB or LF.
; CY with A zero at EOF, nonzero on
; error. Fold CR LF across records.

cbGet:
  ld a,(CbPos)
  cp 128
  jr c,.have
  call cbDmaSet
  ld c,20
  call cbDo
  or a
  jr z,.have
  dec a
  scf
  ret

.have:
  ld e,a
  inc a
  ld (CbPos),a
  ld d,0
  ld hl,CbDma
  add hl,de
  ld b,(hl)
  ld a,(CbCr)
  ld c,a
  xor a
  ld (CbCr),a
  ld a,b
  cp 26
  jr z,.end
  cp 13
  jr z,.cr
  cp 10
  jr nz,.text
  dec c
  jr z,cbGet
  or a
  ret

.cr:
  ld a,1
  ld (CbCr),a
  ld a,10
  or a
  ret

.text:
  cp 9
  ret z
  cp 32
  jr c,.bad
  cp 127
  ccf
  ret

.bad:
  ld a,1
  scf
  ret

.end:
  xor a
  scf
  ret
