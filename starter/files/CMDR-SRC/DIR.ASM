; Fill both panel records from the
; container: panel 0 on ARG1's drive
; or the current one, panel 1 on
; ARG2's or the lowest other mounted
; drive, or a second view of panel
; 0's volume when none is. A failed
; read ends the list early.

vols:
  ld hl,Pan0     ; both records
  ld b,PSIZE*2
  call zero
  ld hl,Pan0+PLBL
  call spaces    ; blank labels
  ld hl,Pan1+PLBL
  call spaces
  ld a,(ARG1)
  call drvOf     ; the drive asked for
  ld (Pan0+PDRV),a
  ld a,$FF       ; no volume found
  ld (Pan0+PIDX),a
  ld (Pan1+PIDX),a
  ld (Pan1+PDRV),a
  xor a
  ld (DescIx),a  ; container index 0

.desc:
  call getDesc
  jr c,.last     ; past the last
  ld a,(Desc+14)    ; drive or FFh
  ld ix,Pan0
  cp (ix+PDRV)
  jr nz,.right
  call setPan    ; the left's
  ld a,(Desc+14)

; The right panel takes the drive
; asked for, the left's too, or else
; the lowest that is not the left's.

.right:
  ld ix,Pan1
  ld hl,ARG2
  ld c,a
  inc a
  cp (hl)
  ld a,c
  jr z,.take     ; the drive asked for
  ld a,(ix+PDRV)
  inc a
  cp (hl)
  ld a,c
  jr z,.next     ; which it has
  ld hl,Pan0+PDRV
  cp (hl)
  jr z,.next     ; the left's own
  cp (ix+PDRV)   ; below the lowest?
  jr nc,.next

.take:
  call setPan

.next:
  ld hl,DescIx
  inc (hl)       ; the next volume
  jr nz,.desc

.last:
  ld a,(Pan1+PDRV)
  inc a
  jr nz,.tables  ; a second drive
  ld hl,Pan0
  ld de,Pan1
  ld bc,PSIZE
  ldir           ; the same volume

; Each panel has its own table and
; marks. The marks start clear: one
; panel shows both counts before it has
; read the other's files, and the last
; program can have left anything there.

.tables:
  ld hl,Tab0
  ld (Pan0+PTAB),hl
  ld hl,Mrk0
  ld (Pan0+PMRK),hl
  ld b,64
  call zero      ; HL: Tab1
  ld (Pan1+PTAB),hl
  ld hl,Mrk1
  ld (Pan1+PMRK),hl
  ld b,64
  call zero
  jp cols        ; where each shows

; Drive A less 1, or the current one
; when that is not 0 to 15.

drvOf:
  dec a
  cp 16
  ret c
  ld a,(CURDSK)
  and $0F
  ret

; Panel IX on drive A shows volume
; (DescIx), described in Desc.

setPan:
  ld (ix+PDRV),a    ; its drive
  ld a,(DescIx)
  ld (ix+PIDX),a    ; its identity
  push ix
  pop hl
  ld bc,PID
  add hl,bc
  ex de,hl       ; DE: the record's id
  ld hl,Desc     ; volume id
  ld bc,4
  ldir
  ld hl,Desc+16  ; label, after the id
  rst name11
  ret

; Scr all spaces, DE its start and HL
; and BC kept. Every draw pays for it.

clrScr:
  push hl
  push bc
  ld hl,Scr
  push hl
  ld de,Scr+1
  ld bc,79
  ld (hl),SPACE
  ldir
  pop de
  pop bc
  pop hl
  ret

; Twenty spaces at HL, or eleven.

fill20:
  ld b,20
  jr fill

spaces:
  ld b,11

; B spaces at HL.

fill:
  ld (hl),SPACE
  inc hl
  djnz fill

noKey:
  ret            ; for a key unused

; Make panel A (0 or 1) active with its
; orientation row shown. Read its
; directory until a read succeeds,
; showing the target first. The keys
; come through goPan.

pick:
  ld (Active),a
  call act
  ld a,1
  ld (Shown),a   ; orientation shown
  ld a,(ix+PSCN)
  dec a
  ret z          ; cached
  ld (ix+PSCN),0    ; Reading
  call stale
  call draw      ; before the wait

; Read IX's directory: every entry of
; the current user but SYS ones, one
; row a name, its end record the
; highest of its extents, as DIR
; counts. The chains by name hash live
; only during the scan. A returned
; disk error, FFh with H nonzero, keeps
; no files, marks the panel failed and
; resets its drive: a failed login can
; leave it logged with no entries.

scan:
  call escKey    ; no marks, B: 0
  ld hl,Heads
  call zero      ; 128 empty chains
  push ix
  pop hl
  ld de,PCNT
  add hl,de
  ld b,6         ; no files yet and
  call zero      ; cursor and top 0
  ld hl,Fcb
  ld a,(ix+PDRV)
  inc a
  ld (hl),a      ; the panel's drive
  inc hl
  ld b,12

.any:
  ld (hl),'?'    ; any name, any EX
  inc hl
  djnz .any
  ld b,23
  call zero      ; the FCB's rest
  ld c,17        ; the first entry

.entry:
  call fcbDo
  inc a
  jr z,.end      ; FFh: end or error
  dec a          ; slot 0 to 3
  rrca
  rrca
  rrca           ; slot times 32
  add a,LOW(DEFDMA)
  ld l,a
  ld h,0         ; HL: the entry
  call addEnt
  ld c,18        ; the next entry
  jr .entry

.end:
  or h           ; H: 0 at the end
  ld a,1         ; read
  jr nz,.failed
  ld (ix+PSCN),a
  jp sortDir

.failed:
  xor a
  ld (ix+PCNT),a
  ld (ix+PCNT+1),a  ; nothing kept
  ld a,2         ; failed

  ld (ix+PSCN),a
  ret
