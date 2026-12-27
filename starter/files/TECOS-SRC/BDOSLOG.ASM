; BDOS directory-record I/O, drive
; login, allocation-vector access and
; drive masks.

; Read the next logical directory record
; at CURTRK/CURSEC into the buffer at
; (DIRPTR). Save its coordinates in
; DIRTRK/DIRSEC for WRITEDIR. Translate
; the sector through XLTPTR and use RAM
; BIOS entries.
; DMABACK restores caller DMA before
; testing status. Only a successful read
; advances CURSEC/CURTRK through ADVSEC.
; Failure enters BADSECT nonlocally.
; Changes AF/BC/DE/HL and BIOS clobbers.

READDIR:
  call HKPOINT
  call CPOUT     ; data before directory
  jp nz,BADSECT  ; card refused it
  ld hl,(CURTRK)

  ld (DIRTRK),hl
  ld hl,(CURSEC)
  ld (DIRSEC),hl
  ld hl,DIRTRK   ; that pair
  call SEEKP

  ld bc,(DIRPTR)
  call BIODMA    ; temporary BIOS DMA
  call BIORDS    ; read before advance
  call DMABACK   ; restore before error
  jr ADVSEC      ; success: next record

; Seek the track word at HL and the
; sector word after it: BIOTRK, the
; skew table at (XLTPTR) through BIOTRN,
; then BIOSEC. Changes AF/BC/DE/HL and
; BIOS clobbers.

SEEKP:
  ld c,(hl)
  inc hl
  ld b,(hl)      ; BC = track
  inc hl
  push hl        ; at the sector word
  call BIOTRK    ; RAM track selection
  pop hl
  ld c,(hl)
  inc hl
  ld b,(hl)      ; BC = logical sector
  ld de,(XLTPTR)
  call BIOTRN    ; logical -> physical
  ld b,h
  ld c,l         ; translated sector
  jp BIOSEC      ; RAM sector selection

; Write the modified buffer at (DIRPTR)
; back to READDIR's saved DIRTRK/DIRSEC
; using the skew table at (XLTPTR). Fall
; into WRDIRNOW. Do not use the
; advancing CURTRK/CURSEC.
; Errors enter BADSECT after DMA
; restoration. Changes AF/BC/DE/HL and
; BIOS clobbers.

WRITEDIR:

  ld hl,DIRTRK   ; READDIR's pair
  call SEEKP

; Write the directory buffer at (DIRPTR)
; using the BIOS's current record
; position. The delete loop enters here
; before freeing blocks, while that
; position still matches READDIR. Other
; callers must establish it first.
; Set directory DMA, write with type 1
; and fall into DMABACK. Failure follows
; BDERR policy. Changes AF/BC/DE/HL and
; BIOS clobbers.

WRDIRNOW:

  ld bc,(DIRPTR)
  call BIODMA    ; temporary BIOS DMA
  ld c,1         ; type 1: directory
  call BIOWRS

; Restore BIOS DMA to the address in
; CURDMA before testing input A, the
; saved BIOS I/O status. A=0 returns.
; Nonzero enters BADSECT without
; resuming this caller.
; This restoration also precedes an I/O
; error returned to the program under
; ERRMODE, set by function 45. Changes
; AF/BC/HL and BIOS SETDMA clobbers.

DMABACK:
  push af        ; status across SETDMA

  ld bc,(CURDMA)
  call BIODMA    ; restore before test
  pop af         ; saved BIOS status
  or a           ; NZ: failed I/O
  ret z
  jp BADSECT     ; nonlocal error 1

; Advance a valid logical directory
; cursor by one record. Compare
; incremented CURSEC with the 16-bit SPT
; at (DPBPTR). Below SPT enters SECSAME.
; Otherwise set CURSEC=0 and increment
; CURTRK. Changes AF/BC/DE/HL.

ADVSEC:

  ld hl,(CURSEC)
  inc hl
  ex de,hl

  ld hl,(DPBPTR)
  ld c,(hl)      ; DPB SPT low byte
  inc hl
  ld b,(hl)      ; SPT high byte
  ex de,hl
  or a           ; unsigned comparison
  sbc hl,bc      ; borrow: below SPT
  jr c,SECSAME
  ld hl,0        ; roll over to sector 0
  ld (CURSEC),hl

  ld hl,(CURTRK)
  inc hl
  ld (CURTRK),hl
  ret

; Recover a same-track next sector: HL
; is incremented CURSEC minus SPT, with
; borrow. BC=SPT. Add BC back and
; publish CURSEC. Changes HL/F.

SECSAME:
  add hl,bc
  ld (CURSEC),hl
  ret

; Bind CURDRV through BIOS SELDSK. E bit
; 0: 0=first login, 1=already logged. A
; zero DPH enters SELFAIL. Import
; XLTPTR/DIRPTR/DPBPTR/ALVPTR from
; DPH+0/8/10/14. Reapply mounted
; read-only state.
; Keep logged vectors, including
; open-FCB reservations, through LOGFAST
; without rescan. Otherwise
; clear/reserve ALV, clear counters and
; scan all records or ceil(saved mark/4)
; for WARMV. LOGDONE sets LOGINV after
; the last record, so a failed read
; leaves the drive unlogged.
; Binding resets search state.
; Default-pointer queries do not bind.
; Changes AF/BC/DE/HL/IX.

LOGIN:
  call LOGTEST   ; Z: not logged
  push af        ; login state across
                 ; BIOS
  ld e,0         ; BIOS E bit 0: first
  jr z,LOGSEL
  inc e          ; already logged

LOGSEL:
  ld a,(CURDRV)
  ld c,a         ; BIOS drive C
  call BIOSEL    ; HL=DPH, 0=absent
  ld a,h
  or l
  jr nz,LOGOK
  pop af         ; balance saved status
  jp SELFAIL     ; no volume: error 4

LOGOK:
  ld (DPHPTR),hl

  ld e,(hl)      ; DPH+0: skew pointer
  inc hl
  ld d,(hl)
  ld (XLTPTR),de

  ld bc,7        ; from DPH+1 to +8
  add hl,bc
  ld e,(hl)      ; buffer pointer low
  inc hl
  ld d,(hl)
  ld (DIRPTR),de
  inc hl
  ld e,(hl)      ; DPH+10: DPB pointer
  inc hl
  ld d,(hl)
  ld (DPBPTR),de
  inc hl         ; skip check-vector
                 ; word
  inc hl
  inc hl
  ld e,(hl)      ; DPH+14: ALV pointer
  inc hl
  ld d,(hl)
  ld (ALVPTR),de

  ld a,(CURDRV)  ; selected drive
  call DRVENT
  inc hl         ; volume flags byte 7
  bit 0,(hl)     ; mounted read-only
  ld hl,ROVEC
  call nz,VSET   ; reapply software bit
  pop af         ; recover login state
  jr nz,LOGFAST  ; keep reservations
  call INITALV   ; clear/reserve ALV

  ld hl,0        ; rebuild counters
  ld (DIRCNT),hl
  ld (DIRUSED),hl

  ld hl,(DPBPTR)
  ld bc,7        ; DPB+7: DRM
  add hl,bc
  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl       ; DRM in HL
  call SRLHL2    ; entries/4
  inc hl         ; floor(DRM/4)+1
  ld (DIRLEFT),hl
  ld de,(WARMV)  ; bounded-rebuild bits
  call VTEST     ; Z: full scan
  jr z,LOGNEW
  call DUPTR     ; saved DPH mark
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ld de,3        ; round up mark/4
  add hl,de
  call SRLHL2

  ld (DIRLEFT),hl

LOGNEW:

; Rebuild allocation state from DIRLEFT
; directory records. NEWSRCH resets the
; cursor. READDIR fetches each record,
; PARDIR processes its four entries and
; DIRLEFT counts down to LOGDONE.
; Binding replaces active search state.
; Default-pointer queries do not enter
; this path.

  call NEWSRCH   ; replace search state

DIRSCAN:

  ld hl,(DIRLEFT)
  ld a,h
  or l
  jr z,LOGDONE   ; all records processed
  call READDIR   ; fetch/advance record
  call PARDIR    ; mark four entries

  ld hl,(DIRLEFT)
  dec hl
  ld (DIRLEFT),hl
  jr DIRSCAN

; LOGFAST preserves the logged vector
; and restores DIRUSED from DPH+6. This
; one-past high-water mark may stay high
; after deletion. It is not a live-entry
; count.
; LOGCNT sets DIRCNT=DRM+1 for total
; capacity and enters NEWSRCH. LOGDONE
; joins it after a scan. Changes
; AF/BC/DE/HL.

LOGFAST:
  call DUPTR     ; saved high-water
  ld e,(hl)
  inc hl
  ld d,(hl)

  ld (DIRUSED),de

LOGCNT:

  ld hl,(DPBPTR)
  ld bc,7        ; DPB+7: DRM
  add hl,bc
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc de         ; total slots=DRM+1
  ld (DIRCNT),de
  jp NEWSRCH     ; reset shared iterator

; Finish a rebuild: retain the maximum
; mark through DUSAVE and save ALVSUM's
; 16-bit sum at DPH+2. Clear dirty byte
; DPH+4 and the current WARMV bit, then
; set the login bit: only a complete
; map is ever marked logged in. Join
; LOGCNT for total capacity and search
; reset. Changes AF/BC/DE/HL.

LOGDONE:
  call DUSAVE    ; retain maximum mark
  call ALVSUM    ; DE=ALV checksum
  ld hl,(DPHPTR)
  inc hl         ; DPH+2 checksum word
  inc hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc hl         ; DPH+4 dirty byte
  ld (hl),0
  ld hl,WARMV    ; clear pending rebuild
  call VCLR
  ld hl,LOGINV   ; publish login bit
  call VSET
  jr LOGCNT
