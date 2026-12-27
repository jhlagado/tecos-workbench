; The rest of the service loader: the
; pages after a failed load, the BIOS
; and vector checks, the registry of
; records and entry to a service.

; After failed INIT or successful
; cleanup of rejected records, scan the
; RAM BIOS JP targets. If a RAM BIOS JP
; targets the service, retain its pages
; with removal disabled and no records:
; SVCRC 2.
; Otherwise free claimed slots, restore
; 0006h from PZTOP, sweep vectors and
; return SVCRC 1.

SVCSCAN:

; First RAM BIOS target high byte.

  ld hl,RAMBIOS+2

; Each JP entry is three bytes.

  ld b,BIOSLEN/3

SVCSC1:
  ld a,(hl)
  call SVCCKA    ; target in service?
  jr nc,SVCHIT
  inc hl         ; next target high byte
  inc hl
  inc hl
  djnz SVCSC1
  ld h,d         ; service page for free
  call SVCFRE    ; clear claimed slots
  ld hl,(PZTOP)  ; previous ceiling
  ld (PZBDOS+1),hl
  call PZSWP
  ld a,1         ; pages released
  jr SVCRET

SVCHIT:
  ld e,DFLG      ; DE at its flags
  xor a
  ld (de),a      ; disable flag bits

SVCKEEP:
  ld a,2         ; failed, pages kept
  ld (SVCRC),a
  jr SVCCOM      ; commit no records

SVCLK:
  pop hl         ; INIT record head
  ld a,h
  or l
  jr z,SVCCOM    ; INIT gave none

; Prepend the new chain. Its last link
; points to the old REGHEAD.

  ld bc,(REGHEAD)

  ld (REGHEAD),hl
  ld hl,(SLN)
  ld (hl),c      ; last new record link
  inc hl
  ld (hl),b

SVCCOM:
  ld a,d         ; lowest resident page
  ld (SVCHEAD),a
  ld h,a
  ld l,0
  ld (PZTOP),hl  ; the commit
  ld a,(SVCRC)   ; 0 loaded, 2 retained

SVCRET:
  ld (SVCRC),a
  cp 1           ; C for 0 before CCF
  ccf            ; C for failures 1/2

; Clear SVCBSY after INIT/REMOVE.
; Keeps flags. Clobbers A.

SVCSHUT:
  ld a,0         ; LD preserves carry
  ld (SVCBSY),a
  ret

; Clear 0038h's first byte if service
; page H claimed RST 7. PZSWP then
; restores its default. Clobbers AF and
; L.

SVCFRE:
  ld l,DFLG
  bit 7,(hl)     ; RST 7 claimed?
  ret z
  xor a
  ld (RST7),a    ; mark for default
  ret

; Call the header-relative offset stored
; at HL, with header page in H.
; Set SVCBSY=80h until SVCSHUT to block
; loads and removals during INIT/REMOVE.
; The callback returns directly to
; SVCCALL's caller. Clobbers A, E and HL
; before entering the callback.

SVCCALL:
  ld a,$80       ; callback busy guard
  ld (SVCBSY),a
  ld e,(hl)      ; the offset's low byte
  inc l
  ld a,(hl)
  add a,h        ; offset high + page
  ld h,a
  ld l,e
  jp (hl)        ; returns to the caller

; Return D = SLDL base page and E =
; exclusive upper page, from the
; resident DOWN byte or the stub page.
; Keeps carry and HL. Clobbers A.

SVCBND:
  ld a,(SLDL)    ; the base page
  ld d,a
  ld e,DOWN      ; DOWN byte offset
  ld a,(de)
  call SVCABV
  ld e,a
  ret

; A = previous owner page or 0.
; Return that page or the stub page for
; 0 as the exclusive upper boundary.
; Keeps carry. Other flags change.

SVCABV:
  inc a          ; INC/DEC keep carry
  dec a          ; Z: original A was 0
  ret nz         ; the owner's page

; No owner above: use the stub page.

  ld a,(STUBAD+1)
  ret

; Test page H or A at SVCCKA against D
; <= page < E. Carry set: outside.
; SVCCK loads A from H.

SVCCK:
  ld a,h

SVCCKA:
  cp d
  ret c          ; below the service
  cp e
  ccf            ; carry at or above E
  ret

; Check DHLEN <= HL < BC, where BC is
; header/image length.
; Requires carry clear on entry,
; supplied by the callers' preceding
; checks.
; Carry set: invalid offset. Clobbers DE
; and HL.

SVCIN:
  ld de,DHLEN
  sbc hl,de      ; carry clear required
  ret c          ; inside the header
  add hl,de      ; restore valid offset
  sbc hl,bc
  ccf            ; carry: at/past end
  ret

; Find an entry table by record name.
; TN_FIND: DE = eight-byte name padded
; with spaces, B = minimum version.
; Carry clear: HL = entry table, A =
; generation. Carry set: no match.
; Keeps DE. Clobbers BC. See abi.inc.

SVFND:
  ld c,b         ; private version in C
  ld b,0         ; 256 records at most

; Find the newest record matching the
; eight-byte name at DE, with version
; at least C.
; Walk at most B records or 256 for B=0.
; Carry clear: HL = entry table, A =
; generation, BC = record address. Carry
; set: no match. Keeps DE.

REGFIND:
  ld hl,(REGHEAD)

REGF1:
  ld a,h
  or l
  scf
  ret z          ; the list's end: none
  push hl        ; save record/inputs
  push de
  push bc
  inc hl         ; skip link to name
  inc hl
  ld b,8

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
  call tsMatch   ; compare B bytes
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