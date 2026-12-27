; The CCP's loader: a COM file read into
; the TPA, with its size check.

; Load CMDFCB through public BDOS
; FCB/DMA calls. Open with function 15:
; Classify FFh open as carry/Z without
; inspecting H. Other results start at
; 0100h.
; Read 128-byte records through READSRC,
; saving the destination pointer. Stop
; at the page-aligned BDOS ceiling from
; 0007h. LOADLIM probes in scratch.
; Nonzero read status enters LOADEND.
; Success publishes LOADTOP through
; LOADOK. Changes BC/DE/HL. A/flags
; follow the result path.

LOADCOM:
  call openCmd
  ret c
  ld hl,TPA      ; TPA first record

LOADLOOP:

  ld a,(PZBDOS+2)
  cp h
  jr z,LOADLIM   ; at ceiling: probe
  push hl        ; keep destination
  ex de,hl       ; DMA destination
  call READSRC   ; set DMA, then read
  pop hl
  or a
  jr nz,LOADEND  ; nonzero read result
  ld de,128
  add hl,de
  jr LOADLOOP

; At the exclusive load ceiling, read
; once into LOADBUF while preserving HL,
; then fall into LOADEND's test. Code 1
; is EOF: LOADOK. Otherwise LOADBAD
; returns carry/NZ: 0 is an extra record
; and other values are read errors. No
; probe data reaches the resident
; ceiling.

LOADLIM:
  push hl        ; keep exclusive
                 ; ceiling
  ld de,LOADBUF  ; probe in LOADBUF
  call READSRC
  pop hl

; Classify a nonzero read result before
; the ceiling: code 1 enters LOADOK,
; otherwise enter LOADBAD. HL is the
; next-record address, preserved around
; READSRC.

LOADEND:
  cp 1
  jr nz,LOADBAD  ; non-EOF read error

; Publish HL as LOADTOP, the
; record-rounded exclusive end (0100h
; for empty input), before requesting
; BDOS 16 close. Its ordinary result is
; unchecked. Return A=close's code with
; carry clear and Z from A. Nonlocal
; aborts do not take that return.

LOADOK:

  ld (LOADTOP),hl
  call DOSSEQ    ; inline close
                 ; descriptor
  DB 16          ; 16: CMDFCB
  or a           ; ignore close result
  ret

; COMVEC's callback, for entry 0100h
; only, with HL=0100h, DE=LOADTOP,
; BC=CMDFCB and A=the loading user. A
; return leaves the launch to the CCP;
; an owner never returns. The shell's
; load leaves it armed.

COMHOOK:
  ld a,d
  dec a
  or e
  ret nz         ; a service's entry
  ld a,(ShCnt)
  or a
  ret nz         ; the shell's own load
  push bc
  push de
  call COMHID
  pop de
  pop bc
  ret

COMHID:
  push hl        ; the callback
  ld hl,TPA
  ld de,(LOADTOP)
  ld bc,CMDFCB
  ld a,(USERNO)
  ret

; Return a non-EOF read failure: input
; NZ comes from LOADEND's CP 1. SCF sets
; carry and keeps NZ, suppressing
; CMDCOM's missing-file fallback.

LOADBAD:
  scf
  ret

; Read the source record into DMA
; address DE. BDOS 26 sets DMA. DOSSEQ
; descriptor 40 selects BDOS 20 on
; CMDFCB. Its decode preserves A/B/HL
; only until BDOS dispatch.
; Ordinary return A: 0 read, 1 EOF or
; another result. BDOS result
; registers/clobbers apply. Each call
; holds its return word above READSRC's
; caller word.

READSRC:
  ld c,26        ; 26: DMA from DE
  call BDOS
  call DOSSEQ    ; inline read
                 ; descriptor
  DB 20          ; 20: CMDFCB
  ret
