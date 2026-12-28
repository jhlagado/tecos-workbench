; Sequential and random record I/O, FCB
; fields, block allocation, zero fill
; and disk positioning. PARAM holds the
; active FCB address.

; Write DMA data at the FCB's CR and
; advance CR after a successful write.
; Used by functions 21, 34 and 40.
; CR=128 advances to the next extent
; first.
; PARAM = FCB address. ZEROFIL bit 0
; requests zeroing of a new block.
; Returns A=0 written, 1 directory full
; or failed close, 2 disk full. Disk
; errors take BADSECT.
; Clobbers every register, SEQREC and
; WRTYPE. ADVEXT also clobbers
; TARGEX/TARGS2.

WRITESEQ:
  call FCBCR     ; HL at CR
  ld a,(hl)
  cp 128         ; CR 0..127: a record
                 ; in this extent
  jr c,WRITEPOS
  call ADVEXT    ; open/make next extent
  or a
  ret nz         ; 1: no directory entry
                 ; for it
  call FCBCR     ; new extent's CR=0
  ld a,(hl)

; Write DMA data to record A, 0..127, of
; PARAM's FCB extent. Allocate a block
; if its map cell is empty. Returns as
; WRITESEQ.

WRITEPOS:
  ld (SEQREC),a  ; record within extent
  xor a          ; type 0: existing
                 ; block
  ld (WRTYPE),a
  call FCBLOCK   ; DE: block, 0 if none
  ld a,d
  or e

  jr nz,WRITEBLK
  call ALLOCBLK  ; allocate/map block
  or a
  ret nz         ; 2: the disk is full
  ld a,2         ; type 2: new block
  ld (WRTYPE),a  ; skip BIOS preread
  ld a,(ZEROFIL)
  rra            ; carry: zero fill

; Zero all records in block DE when
; requested. ZEROBLK preserves DE.

  call c,ZEROBLK

; Write DMA data to record SEQREC in
; block DE using WRTYPE.
; Success advances CR and returns A = 0.
; A failed write leaves CR on that
; record and takes BADSECT. ERRMODE, set
; by function 45, selects return to the
; program or warm-boot abort.

WRITEBLK:
  call POSREC    ; set BIOS position
  ld a,(WRTYPE)
  ld c,a         ; BIOS write type
  call BIOWRS
  or a

  jr nz,WRITEBAD
  jr ADVWRITE    ; advance after success

; BADSECT does not return here.

WRITEBAD:
  jp BADSECT

; Advance PARAM's FCB past CR=128. Close
; the old extent before opening or
; making the next one.
; Returns A=0 with CR=0 in the next
; extent. A failed close or full
; directory returns A=1 with the old
; EX/S2 and CR=128 so a later write can
; retry. So does a disk error returned
; to the program before the next extent
; is open or made.
; Clobbers every register.

ADVEXT:
  call CLOSEFCB  ; publish old extent
  inc a          ; Z: close returned FFh
  ld a,1         ; failure: keep CR128
  ret z
  call NEXTEXT   ; open next, keep old
  or a
  jr z,EXTCLEAR  ; found: map in FCB
  call MAKEFCB   ; make missing extent
  inc a
  jr z,EXTFULL   ; FFh: directory full

; Next extent ready: set CR=0, settle
; the extent and return A=0.

EXTCLEAR:
  call FCBCR
  xor a
  ld (hl),a      ; first extent record
  ld (EXBACK),a  ; extent settled
  ret            ; A=0: extent ready

; No new directory entry: restore the
; old EX/S2 from TARGEX/TARGS2. CR
; remains 128. Return A=1.

EXTFULL:
  call EXUNDO    ; old EX/S2 back
  ld a,1         ; directory full
  ret

; After a successful write, increment CR
; and raise RC if needed. Clear S2 bit 7
; so close publishes the changed FCB.
; PARAM = FCB address. Returns A=0.
; Clobbers B, DE, HL and F.

ADVWRITE:
  call FCBCR
  inc (hl)       ; next CR
  ld a,(hl)
  ld b,a         ; B = the new CR
  ld de,15
  call FCBOFF    ; RC: record count
  cp (hl)
  jr c,WRITERC   ; RC already higher
  ld (hl),b      ; raise RC to new CR

WRITERC:
  dec hl         ; S2 precedes RC
  res 7,(hl)     ; mark FCB changed
  xor a          ; 0: written
  ret

; Function 20: read the FCB's next
; record into DMA. Return READSEQ's
; result through RETA.

FNREADSQ:
; Fall through.

; Read PARAM's FCB record CR into DMA.
; Advance CR after a successful read.
; CR=128 closes and opens the next
; extent first. Returns A=0 read, 1 with
; no record read. A=1 includes failed
; close, absent extent, RC exhaustion or
; a missing map cell.
; Disk errors take BADSECT. Clobbers
; every register and SEQREC.

READSEQ:
  call FCBCR     ; HL at CR
  ld a,(hl)
  cp 128         ; record in this extent
  jr c,READCHK

; Close before reopen replaces the map.
; Publish this FCB's new blocks and
; record count to the directory first.
; A disk error returned to the program
; during the open leaves the old EX/S2
; and CR=128. Otherwise the
; FCB keeps the next EX/S2, found or
; not, as CP/M 2.2 does.

  call CLOSEFCB
  inc a
  jr z,READ_EOF  ; FFh: the close failed
  call NEXTEXT   ; open next extent
  ld hl,EXBACK
  ld (hl),0      ; extent settled
  or a

; No next extent on disk.

  jr nz,READ_EOF
  call FCBCR
  xor a
  ld (hl),a      ; first extent record

; Read CR with HL at that field,
; checking RC and the allocation map
; first. Returns as READSEQ.

READCHK:
  ld a,(hl)
  ld (SEQREC),a  ; record within extent
  ld b,a
  ld de,15
  call FCBOFF    ; HL at RC, the
                 ; extent's record count
  ld a,(hl)      ; RC
  cp b
  jr z,READ_EOF  ; CR at record count
  jr c,READ_EOF  ; CR exceeds count
  call FCBLOCK   ; DE: mapped block
  ld a,d
  or e
  jr z,READ_EOF  ; no block: no record
  call POSREC    ; set BIOS position
  call BIORDS
  or a
  jp nz,BADSECT  ; error: keep CR
  call FCBCR     ; read: advance CR
  inc (hl)
  xor a          ; 0: read
  ret

; Return A=1 with no record read.

READ_EOF:
  ld a,1         ; 1: no record read
  ret

; Function 33: read FCB random record
; r0-r1 into DMA. Returns A=0 read, 1
; unwritten record, 3 failed close, 4
; absent extent or 6 past record 65535.
; After successful preparation, any
; ordinary read return restores CR to
; SEQREC.

FNRREAD:
  xor a          ; ZEROFIL 0: a read
  ld (ZEROFIL),a
  call RANDPREP  ; prepare random record
  jr c,RANDRET   ; carry: A = the error
  call READSEQ   ; read and advance CR
  jr RANDDONE

; Function 34: write DMA data to FCB
; random record r0-r1. Returns as
; function 40.
; ZEROFIL=0 for reads/sequential writes.
; Random writes set bit 7 for RANDMISS.
; Function 40 also sets bit 0 to zero
; each newly allocated block.

FNRWRITE:
  ld a,$80       ; a write, no zero fill
  jr RANDWRT

; Function 40: random write with every
; record of a new block zeroed first.
; Returns A=0 written, 2 disk full, 3
; failed close, 5 directory full or 6
; past record 65535. CR restoration
; follows RANDDONE after any ordinary
; operation return.

FNWRZERO:
  ld a,$81       ; write with zero fill

; Write in mode A through ZEROFIL. ROFCB
; handles read-only drive/file errors
; without returning here. Prepare the
; target, write it and return the result
; through RANDDONE/RANDRET.

RANDWRT:
  ld (ZEROFIL),a
  call ROFCB     ; read-only error path
  call RANDPREP  ; prepare random record
  jr c,RANDRET   ; carry: A = the error
  call WRITESEQ  ; write and advance CR

; After RANDPREP succeeds, a returning
; READSEQ/WRITESEQ operation reaches
; this tail even with ordinary nonzero
; A. Restore CR to SEQREC and return A
; unchanged to the program.

RANDDONE:
  push af        ; the result
  call FCBCR
  ld a,(SEQREC)
  ld (hl),a      ; restore requested CR
  pop af

; Return random-operation result A to
; the program through RETA.

RANDRET:
  ret

; Prepare FCB random record r0-r2:
; select its extent and set CR. A write
; makes an absent extent. PARAM = FCB
; address. ZEROFIL is nonzero for a
; write.
; Carry clear/A=0: ready. Carry set: A=3
; failed close, 4 absent read extent, 5
; directory full or 6 past record 65535.
; Clobbers every register, SEQREC,
; TARGEX and TARGS2.

RANDPREP:
  call FCBCR
  inc hl
  ld c,(hl)      ; C = r0
  inc hl
  ld d,(hl)      ; D = r1
  inc hl
  ld e,(hl)      ; E = r2
  ld a,e         ; r2 must be zero
  or a
  ld a,6         ; past record 65535

; Reject before changing FCB fields.

  jr nz,RANDFAIL
  ld a,c
  and $7F        ; record within extent
  ld (SEQREC),a

  ld a,c
  rlca           ; r0 bit 7 to EX bit 0
  ld a,d
  rla            ; record / 128
  and $1F        ; in EX's five bits
  ld (TARGEX),a

  ld a,d         ; record / 4096
  rrca           ; r1 high4, r2=0
  rrca
  rrca
  rrca
  and $0F        ; the module
  ld (TARGS2),a

  call FCBEX
  ld a,(hl)
  and $1F        ; the FCB's EX
  ld b,a
  ld a,(TARGEX)
  cp b

; Different extent: close and reopen.

  jr nz,RANDOPEN
  inc hl
  inc hl
  ld a,(hl)
  and $3F        ; S2 without flags
  ld b,a
  ld a,(TARGS2)
  cp b
  jr z,RANDPOS   ; same extent: set CR

; Close first to publish the old FCB's
; RC and map. EXOPEN puts the requested
; EX/S2 in the FCB, saves the old
; identity in TARGEX/TARGS2 and arms
; EXBACK, so a disk error returned to
; the program restores it.
; Open the requested extent or continue
; at RANDMISS. Open sets S2 bit 7.

RANDOPEN:
  call CLOSEFCB
  inc a          ; Z: close returned FFh
  ld a,3         ; failed close
  jr z,RANDFAIL
  call EXOPEN    ; open target into FCB
  or a

; Target extent has no directory entry.

  jr nz,RANDMISS

; Set CR=SEQREC and settle the extent.
; Return carry clear and A=0 with the
; target extent ready.

RANDPOS:
  call FCBCR
  ld a,(SEQREC)
  ld (hl),a      ; CR on the record
  xor a          ; 0 and no carry: ready
  ld (EXBACK),a  ; extent settled
  ret

; Absent extent: a read returns 4. A
; write makes the extent or returns 5
; for a full directory.
; On either failure, EXUNDO restores the
; old EX/S2 to match the surviving
; RC/map, so a later call opens the
; target again. Returns as RANDPREP.

RANDMISS:
  ld a,(ZEROFIL)
  or a           ; zero: a read
  ld a,4         ; absent read extent
  jr z,RANDBACK
  call MAKEFCB   ; make target extent
  inc a
  jr nz,RANDPOS  ; made: set target CR
  ld a,5         ; FFh: directory full

RANDBACK:
  ld b,a         ; save error for swap
  call EXUNDO    ; restore old EX/S2
  ld a,b

; Return carry set with error code A.

RANDFAIL:
  scf            ; target not ready
  ret

; While EXBACK is armed, disarm it and
; swap back the old EX/S2 that EXOPEN
; kept in TARGEX/TARGS2. RANDBACK,
; EXTFULL and BDERR use it.
; Keeps B. Clobbers A, C, DE and HL.

EXUNDO:
  ld hl,EXBACK
  ld a,(hl)
  ld (hl),0      ; disarmed
  or a
  ret z          ; nothing to restore

; Swap PARAM's FCB EX/S2 with adjacent
; TARGEX/TARGS2. Used to select the
; requested extent or restore its
; predecessor.
; Keeps B. Clobbers A, C, DE and HL.

EXSWAP:
  call FCBEX     ; HL at EX
  ld de,TARGEX
  call SWAPB     ; EX with TARGEX
  inc hl         ; skip S1 to S2

; Swap bytes at HL and DE, then advance
; both pointers.
; Clobbers A, C, DE and HL.

SWAPB:
  ld a,(de)
  ld c,(hl)
  ld (hl),a
  ld a,c         ; old HL byte from C
  ld (de),a
  inc hl
  inc de
  ret
