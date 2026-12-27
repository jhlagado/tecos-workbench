; Restore RSLBUF after MOUNT and
; ALVINIT. Match retained entries and
; slot capacities before changing
; DRVTAB/DRVIDX/DPHs. Early failure
; leaves default mappings, but
; scratch/cache/card effects remain.
; Success retains slots and TPA.
; RSLIDX/RSLTMP are scratch. Cold caller
; supplies maskable exclusion. Change
; AF/BC/DE/HL/IX. No public A/flag
; result.

RESEL:
  ; Never restore a set missing SYSTEM.
  call sysDrv
  jr nz,.old
  ld a,(RSLBUF+2*DRVESZ+6)
  cp GEO8M
  ret nz
.old:

; Drive A with geometry 0 means no saved
; selection. Other geometry-zero entries
; stay empty even if the card
; names them.

  ld a,(RSLBUF+6)
  or a
  ret z
  ld hl,0

  ld (RSLIDX),hl
  xor a
  ld (RSLIDX+2),a
  ld (MNTI),a

RSWALK:
  ld a,(MNTI)
  call DESCIX
  ret nz
  ld hl,RSLTMP
  call MNFILL
  ld c,0
  ld de,RSLBUF

RSDRV:
  call RSEQ
  jr nz,RSNEXT

; Use the first retained drive whose
; eight-byte entry matches. A second
; identical retained entry stays
; unmatched and prevents publication.

  call VSLOT
  ret c
  ld hl,RSLIDX
  ld b,0
  add hl,bc
  ld a,(MNTI)
  inc a
  ld (hl),a
  jr RSDESC

RSNEXT:
  ld hl,DRVESZ
  add hl,de
  ex de,hl
  inc c
  ld a,c
  cp MAXDRV
  jr c,RSDRV

RSDESC:
  ld hl,MNTI
  inc (hl)
  ld a,(MNTCNT)
  cp (hl)
  jr nz,RSWALK

; Every retained geometry-nonzero entry
; must have an index before publication.

  ld c,0

  ld hl,RSLBUF+6
  ld de,RSLIDX

RSCHK:
  ld a,(de)
  or a
  jr nz,RSCHK1
  or (hl)
  ret nz

RSCHK1:
  inc de
  ld a,l         ; RSLBUF fits one page
  add a,DRVESZ
  ld l,a
  inc c
  ld a,c
  cp MAXDRV
  jr c,RSCHK

; Publish entries and indices together,
; then rebuild DPHs for nonempty drives.
; Unretained drives stay empty. After
; valid matches this phase has no card
; read or checked failure.

  ld hl,RSLBUF
  ld de,DRVTAB
  ld bc,MAXDRV*DRVESZ+MAXDRV
  ldir
  ld c,0

RSDPH:
  ld a,c
  call DRVENT
  ld a,(hl)
  or a
  jr z,RSDPH1
  push bc
  ld e,c
  ld c,a
  ld a,e
  call MNDPH
  pop bc

RSDPH1:
  inc c
  ld a,c
  cp MAXDRV
  jr c,RSDPH
  ret

; Compare eight bytes at DE with RSLTMP,
; stopping at the first mismatch. Return
; Z only if all match. Keep C and
; original DE. Change AF/B/HL. Equality
; leaves HL past eight bytes and B=0.
; Otherwise HL names the differing byte.

RSEQ:
  push de
  ld hl,RSLTMP
  ld b,DRVESZ
  call tsMatch   ; compare B bytes
  pop de
  ret

; Volume services: B=drive for mount,
; E=index for mount/describe. Describe
; takes HL->32 writable bytes. Return
; A=0/Z, carry clear, or A=TN_EBAD/carry
; with Z unspecified. Keep IY. Other
; registers and alternates may change.
; Stack bound: 24 bytes below return,
; dispatch included. Mount calls public
; BDOS with no active caller BDOS call.

VSMNT:
  call VSIN
  jr VMNT

; Describe copies all 32 card-descriptor
; bytes, replacing only DMOUNT with the
; current drive or FFh. A rejected query
; performs no output copy. Scratch/cache
; may still change, including writes to
; an aliased caller buffer.

VSDSC:
  call VSIN
  ld a,e
  ex de,hl
  call VDESC
  jp nz,VBAD
  push ix
  pop hl
  ld bc,DSCSZ
  ldir
  ex de,hl

  ld de,DMOUNT-DSCSZ
  add hl,de
  ld (hl),a
  xor a
  ret

; Mount descriptor E on drive C,
; replacing its current volume. Reject
; any already-mounted descriptor,
; including this drive. The shell
; handles that case before calling.
; Check the slot and complete global
; VFLUSH before publication. Early
; failure keeps drive assignment, not
; all cache/card effects. Finish through
; VMNTRS reset/reselection.

VMNT:
  ; C stays mounted for system loads.
  call sysDrv
  jr nz,.usual
  ld a,c
  cp 2
  jr nc,VBAD
.usual:
  ld a,c
  cp MAXDRV
  jr nc,VBAD
  ld a,(SOPEN)
  or a
  jr z,.free
  ld a,(SFCB)
  dec a
  cp c
  jr z,VBAD

.free:
  ld a,e
  call VDESC
  jr nz,VBAD
  inc a
  jr nz,VBAD
  call VSLOT
  jr c,VBAD
  call VFLUSH
  jr nz,VBAD

; Change DMOUNT only in MNBUF, clear the
; old RAM entry and install the new
; entry/DPH. Publish DRVIDX=index+1
; separately. No card descriptor
; is rewritten.

  ld (ix+DMOUNT),c
  call lblSet    ; the prompt's label
  push bc
  push de
  ld a,c
  call VCLEAR
  call MNONE
  pop de
  pop bc
  ld hl,DRVIDX
  ld b,0
  add hl,bc
  inc e
  ld (hl),e
  jr VMNTRS

; Return carry if drive C (0..2) has no
; allocation vector for IX. Refuse the
; retired geometries below GEO2M. No
; slot is big enough for one above
; GEO8M. A large volume with default C
; goes only on C, any other only on A
; or B. Keep C/DE/IX.
; Change AF/B/HL.

VSLOT:
  ld a,(ix+DGEOM)
  cp GEO2M
  ret c          ; retired geometry
  cp GEO8M
  jr nz,.normal
  ld a,(ix+DMOUNT)
  cp 2
  jr z,.fixed
  ld a,c
  cp 2
  jr nz,.normal
  scf
  ret

.fixed:
  ld a,c
  cp 2
  ret c          ; A or B

.normal:
  ld hl,DRVSLOT
  ld b,0
  add hl,bc
  ld a,(ix+DGEOM)
  sub GEO2M-1    ; 1 small, 2 large
  ld b,a
  ld a,(hl)
  cp b
  ret

; Reset drive C for a mount: clear
; BUFOK and pass mask 1<<C to public
; BDOS function 37. It clears
; LOGINV, ROVEC and WARMV, leaving the
; next selection to rebuild the
; directory/vector. BENTRY uses
; OLDSP/STKTOP and RETWORD restores the
; service stack.

VRESET:
  xor a
  ld (BUFOK),a
  ld a,c
  call MASKA     ; drive bit in HL
  ex de,hl
  ld c,37
  call BDOS

VOK:
  xor a
  ret

; Return A=TN_EBAD with carry set. Keep
; prior Z and all earlier effects.

VBAD:
  ld a,TN_EBAD
  scf
  ret

; Reset mounted drive C through
; VRESET/BDOS 37. Query the default (25)
; and select again (14) only if it is
; this drive, so 27/31 use its new
; DPB/vector. Fatal BDOS errors end the
; program. A returned error gives
; TN_EBAD/carry with the drive not
; logged in. Neither rolls back the
; published mapping. The saved drive is
; popped before reselection. Success
; returns A=0/Z, carry clear.

VMNTRS:
  push bc
  call VRESET
  ld c,25
  call BDOS
  pop de
  cp e
  jr nz,.done
  ld c,14
  call BDOS
  or a           ; FFh: login failed
  jr nz,VBAD

.done:
  ld hl,$FFFF    ; end any old search
  ld (SRCHIDX),hl
  jr VOK

; Set C=B and MNTCB=FFh, forcing the
; next metadata request to refill even
; on a tag hit. Keep B/DE/HL and
; incoming flags. Return A=FFh. No
; validation or cache walk here.

VSIN:
  ld c,b
  ld a,$FF
  ld (MNTCB),a
  ret

; Globally flush dirty lines before a
; drive change. Keep BC=drive, DE=index
; and IX=descriptor. Return A=FFh/Z if
; all succeeded or none needed, NZ if
; any failed. Clean successful lines and
; keep failed ones dirty for retry, so a
; directory written later cannot name
; data the card lacks. Continue after
; errors. Change AF/HL and mapping
; scratch. CWRITE remaps the current
; BIOS request, not arbitrary SDLBA.
; This write-only path leaves
; I unchanged.

VFLUSH:
  push bc
  push de
  push ix

; CDI/CEI restore sampled maskable IFF
; while keeping flush A/flags. DI does
; not exclude NMI.

  call CDI
  ld a,NLINES    ; no line excluded
  call CFLUSH
  call CEI
  pop ix
  pop de
  pop bc
  ret

; Clear a drive's RAM entry and index. A
; and C must name the same valid drive.
; Keep C. Change AF/B/DE/HL, with B=0.
; Leave DPH, slots and vector addresses
; intact. No flush here.

VCLEAR:
  push bc
  call DRVENT
  ld de,-6
  add hl,de
  ld b,DRVESZ

VCL1:
  ld (hl),0
  inc hl
  djnz VCL1
  pop bc
  ld hl,DRVIDX
  ld b,0
  add hl,bc
  ld (hl),0
  ret

; Read descriptor index A into shared
; MNBUF. Return IX=MNBUF/Z and A=current
; drive or FFh for none. Range failure
; gives A=FFh/NZ. Read failure gives NZ
; without a valid IX result. Keep BC/DE.
; Change AF/HL/IX and MNTI/MNBUF. The
; descriptor lasts until later metadata
; scratch use. No rollback or
; reentrancy protection.

VDESC:
  ld hl,MNTCNT
  cp (hl)
  jr nc,VDNO
  push bc
  push de
  ld (MNTI),a
  call DESCIX
  ld a,(MNTI)
  ld d,a
  jr nz,VDX
  inc d
  ld hl,DRVIDX
  ld b,MAXDRV
  ld e,0

VDS1:
  ld a,(hl)
  cp d
  ld a,e
  jr z,VDX
  inc hl
  inc e
  djnz VDS1
  ld a,$FF
  cp a

VDX:
  pop de
  pop bc
  ret

VDNO:
  or $FF
  ret

; One absolute transfer for card
; maintenance. Keep the flush and SD
; transfer under one interrupt mask.
; A failed write may change the card,
; so discard clean tags before CMD24.

rawBlock:
  ld a,b
  cp 2
  jp nc,VBAD
  push hl
  push de
  push bc
  call CDI
  call CFLALL
  pop bc
  pop hl         ; LBA pointer
  pop de         ; buffer
  jr nz,.end
  push de
  ld a,b
  ld de,SDLBA
  ld bc,4
  ldir
  or a
  jr z,.read
  call tagClear
  xor a
  ld (BUFOK),a
  ld (SDXB),a
  dec a
  ld (MNTCB),a
  pop hl
  call SDWRITE
  jr .end

.read:
  ld (SDXB),a
  pop hl
  call SDREAD
.end:
  call CEI
  ret z
  jp VBAD
