REGF2:
  ld a,(de)
  cp (hl)
  jr nz,REGF3    ; another name
  inc de
  inc hl
  djnz REGF2
  ld a,(hl)      ; the version
  cp c
  jr c,REGF3     ; version too old
  inc hl         ; HL = its entry table
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  pop bc         ; discard saved inputs
  pop de         ; restore name pointer
  pop bc         ; BC = the record

; Return A = SVCGEN with carry clear.

  ld a,(SVCGEN)  ; changes on removal
  or a           ; carry clear: found
  ret

REGF3:
  pop bc         ; on to the next record
  pop de
  pop hl
  ld a,(hl)      ; by its link
  inc hl
  ld h,(hl)
  ld l,a
  djnz REGF1     ; until the limit
  scf
  ret

; NAME.SVC: enter the one installed
; service whose ready record asks to be
; entered and holds CMDFCB's name, with
; no file read. With none, install the
; file, from the current drive or, with
; no drive named, the system drive as
; a COM; if its record asks, enter it,
; removing it if it never became ready.
; Two or more are refused. Text after
; the name is the entry's tail.

SVCRUN:
  call EXFIND    ; A=matches, C=page
  dec a
  jr z,SVCENT    ; one: enter it
  inc a
  jr nz,SVBAD    ; two or more
  call SVCGO     ; install
  jp c,SVCFAIL   ; CCP failure path
  ld a,(SVCHEAD)
  ld h,a
  call EXMAG     ; a record?
  jp nz,STARTED  ; none: installed only
  inc l
  bit 1,(hl)     ; enter on install?
  jp z,STARTED
  call EXFIND    ; ready, same name?
  dec a
  jr z,SVCENT
  call SVCUNL    ; never ready: remove
  jr SVBAD

; C is the service's page. Add it to the
; record's entry offset, which svcCore
; bounded in the resident image. A word
; that was relocated carries here: page
; plus page, each at least 80h.

SVCENT:
  ld h,c
  ld l,DHLEN+4   ; entry offset
  ld e,(hl)
  inc l
  ld a,(hl)
  add a,h        ; offset high + page
  jr c,SVBAD     ; relocated word
  ld d,a
  ex de,hl       ; HL = entry address
  jp CMDRN1

SVBAD:
  jp BADCMD

; Count installed services whose ready
; execution record holds CMDFCB's eight
; name bytes. Walk SVCHEAD and DOWN.
; Returns A = B = count and C = the
; last match's page. Clobbers DE and HL.

EXFIND:
  ld bc,0        ; count, page
  ld a,(SVCHEAD)

EXF1:
  or a
  jr z,EXFE      ; owner list ended
  ld h,a
  call EXREC     ; ready record?
  jr nz,EXFN
  ld l,DHLEN+6   ; its install name
  ld de,CMDFCB+1
  push bc        ; keep count, page
  ld b,8

EXF2:
  ld a,(de)      ; the command's name
  cp (hl)
  jr nz,EXF3     ; another name
  inc de
  inc hl
  djnz EXF2      ; Z after all eight

EXF3:
  pop bc
  jr nz,EXFN
  inc b          ; one more match
  ld c,h

EXFN:
  ld l,DOWN
  ld a,(hl)      ; next owner page
  jr EXF1

EXFE:
  ld a,b
  ret

; Z if page H's image starts with an
; execution record that INIT has set
; ready and that asks to be entered.
; Clobbers A and L.

EXREC:
  call EXMAG
  ret nz         ; no record
  inc l
  ld a,(hl)      ; state byte
  cpl
  and 3          ; Z: ready and enter
  ret

; Z if page H's image starts with "EX"
; and version 1. Leaves L at the
; version byte and carry clear on Z.
; Clobbers A and L.

EXMAG:
  ld l,DHLEN     ; image offset 0
  ld a,(hl)
  cp 'E'
  ret nz         ; no magic
  inc l
  ld a,(hl)
  cp 'X'
  ret nz         ; no magic
  inc l
  ld a,(hl)
  dec a          ; version 1
  ret

; Loaded display drivers

; CON CRT: load VDP.SVC through SVCGO
; unless CRT already has a table. CON
; GLCD: load GLCD.SVC unless UC1 has
; GLCD.SVC's. Carry clear: installed.
; On returned carry-set failure,
; restore the CON: field to CONMOD.
; Default BDOS disk errors may exit
; without returning here. Clobbers AF,
; BC, DE and HL.

VDPLD:
  ld a,(VDVEC+1)
  ld hl,VDPFCB   ; VDP.SVC name
  jr DSPLD

GLCLD:
  ld a,(GLVEC+1)
  ld hl,GLCFCB   ; GLCD.SVC name

DSPLD:
  or a
  ret nz         ; loaded, carry clear
  ld de,CMDFCB
  ld bc,12       ; drive, name and type
  ldir
  call sysDrv
  ld (CMDFCB),a
  call SVCGO
  ret nc         ; installed
  call CONRST    ; restore current mode
  scf            ; refused
  ret

; Read the service named by CMDFCB and
; install it. If its page holds VDP.SVC's
; or GLCD.SVC's table, select its mode,
; CRT or UC1, unless the other display
; service's console is in effect. A
; display service's load ends CON LCD's
; choice. Carry set: read/install
; failed. SVCRC=4 no file staged, 0
; before INIT, 1 clean
; failure, 2 pages retained. SVCRA
; holds INIT's A or 0 after record
; rejection. Early failures leave it
; unchanged. Clobbers AF, BC, DE and
; HL.

SVCGO:
  ld hl,TPA      ; ordinary CCP has no live image

; Private live-load entry. HL bounds
; all live image, stack and workspace
; bytes exclusively. Include the return
; frame if the caller's SP is in TPA.
; Fixed OS stacks are in WSBASE..BFFFh.
; The public bridge captures its frame
; before calling the shared bound check.

svcLive:
  xor a
  ld (SVCRC),a   ; bounds refuse before file I/O
  ex de,hl       ; caller's protected bound
  ld hl,0
  add hl,sp      ; first saved return byte

; HL is the captured entry SP, before
; any shared-check CALL. DE protects the
; explicit image/stack/workspace end.

svcFrame:
  ld bc,WSBASE
  push hl        ; ADD would replace comparison C
  or a
  sbc hl,bc
  pop hl         ; restore SP, retain comparison C
  jr nc,.limit   ; fixed OS workspace stack
  inc hl
  inc hl         ; exclusive end of both bytes
  or a
  sbc hl,de
  jr c,.limit   ; explicit bound already higher
  add hl,de
  ex de,hl

.limit:
  ld (SlLimit),de
  ld hl,(PZTOP)
  or a
  sbc hl,de      ; no allocation can reach the top
  ret c
  scf
  ret z          ; equality refuses before file I/O
  ld a,(SVCBSY)
  or a
  jp nz,SLFAIL   ; no reads in a callback
  ld a,4         ; absent until opened
  ld (SVCRC),a
  push iy        ; save caller's IY
  call svcFind   ; direct, then system
  pop iy         ; restore caller's IY
  ret c
  ld hl,VDVEC+1  ; VDP table page
  ld b,CMCRT

.mode:
  ld a,(SVCHEAD)
  xor (hl)       ; not this: carry clear
  jr z,.show
  inc hl
  inc hl         ; GLVEC+1, the GLCD's
  inc b
  inc b          ; UC1
  bit 2,b
  jr z,.mode
  ret            ; no display's

.show:
  ld hl,CONDEV
  res 5,(hl)     ; CDLCW: CON LCD's
  ld a,(hl)
  and CDGLC+CDVDC
  ret nz
  ld a,b         ; field and active mode
  jp CONSW

; Public resident-control bridge. Keep
; ownership policy in the supervisor.
; Load copies the caller's FCB before
; using the existing command machinery.
; Every ordinary result includes the
; accepted top and removal generation.

svcRes:
  ld a,i         ; IFF2 must be disabled
  jp pe,.bad
  ld a,(HKBUSY)
  or a
  jr nz,.bad     ; no worker callback
                 ; entry
  ld a,(SVCBSY)
  or a
  jr nz,.bad     ; no INIT/REMOVE entry
  ld a,b
  cp RES_TOP
  jr z,.state    ; query changes no
                 ; residents
  or a
  jr z,.load
  dec a
  jr nz,.bad     ; only LOAD, UNLD and
                 ; TOP
  ld de,(PZTOP)
  or a
  sbc hl,de      ; caller's expected top
  jr nz,.bad
  call SVCUNL
  jr .state

.load:
  push hl        ; protected exclusive
                 ; end
  ex de,hl       ; caller's readable FCB
  ld de,CMDFCB
  ld bc,36
  ldir
  pop hl
  xor a          ; no image read on bad
                 ; bounds
  ld (SVCRC),a
  ex de,hl       ; protected bound in DE
  ld hl,0
  add hl,sp      ; bridge caller's frame
  call svcFrame
  ld de,(SVCRC)  ; E outcome, D INIT
                 ; status
  jr .state

.bad:
  scf

.state:
  ld hl,(PZTOP)  ; actual accepted top
  ld a,(SVCGEN)
  ld b,a         ; includes successful
                 ; removals
  jp c,HWSNO
  xor a
  ret

