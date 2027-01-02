; Each switch checks both the newest
; service and its generation. No return
; through the CCP stack.

BootRoot  EQU   LIVEBASE+SUP_ROOT
BootTop   EQU   LIVEBASE+SUP_TOP
BootGen   EQU   LIVEBASE+SUP_GEN

%IF Tbug
diskWhy:
  ld de,LIVEBASE+136
  jp report
needAsm:
  ld de,NeedTas
  jp report
NeedTas:  DB    "Run TAS on the ASM file."
          DB    13,10,"$"
%ENDIF
supRun:
  ld a,'O'

.disk:
  ld (LIVEBASE+133),a
  ld hl,ROUTE
  push hl
  ld hl,SavFile  ; W, K and C save
  cp 'W'
  jr z,.file
  cp 'K'
  jr z,.file
  cp 'C'
  jr z,.file
  ld hl,DiskFile

.file:
  ld bc,8
  jr .put

.advance:
  ld a,(hl)
  or a
  jr nz,.next
  ld hl,ROUTE

.next:

; In the route, TE names the Editor and
; TB the Debugger.

  ld bc,8
  push hl
  add hl,bc
  ex (sp),hl
  ld a,(hl)
  cp 'T'
  jr nz,.put
  inc hl
  ld a,(hl)
  dec hl
  cp 'E'
  jr z,.ed
  cp 'B'
  jr nz,.put
  ld hl,DbgFile
  jr .put

.ed:
  ld hl,EdFile

.put:
  ld de,LIVEFCB+1
  ldir

; LDIR leaves B=RES_LOAD (0).

  call swap
  jr c,.fail
  ld de,ToolId
  ld bc,$0300+TN_FIND
  call TEC_SVC
  jr c,.wrong
  ld a,(LIVEBASE+SUP_TOP+1)
  cp b           ; record and entry
  jr nz,.wrong   ; must be in child
  cp h
  jr nz,.wrong
  ld ix,LIVEBASE
  ld de,.remove  ; Child returns here.
  push de
  jp (hl)

.wrong:
  ld a,(LIVEFCB+6)
  cp 'S'         ; Report LIVE_SAV only
  jr z,.remove   ; after removal.
  xor a          ; fail after pop

.remove:
  push af
  ld b,4         ; changed blocks to

.flush:          ; the card at handover
  push bc
  ld c,48
  call BDOS
  pop bc
  inc a
  jr nz,.clean
  djnz .flush
  pop af         ; fail after pop
  xor a
  push af

.clean:
  ld b,RES_UNLD
  call swap
  pop de
  pop hl
  ret c
  ld a,d
  cp 'N'
  jr z,.advance
%IF Tbug
  cp 'B'         ; Aborted Editor entry.
  ld hl,ROUTE
  jp z,.next
  cp '!'
  jp z,diskWhy
  cp 'A'
  jp z,needAsm
%ENDIF
  cp 'D'         ; disk service done
  ret z

.sent:
  ld a,d         ; Disk acts on any
  or a           ; other result.
  jp nz,.disk    ; past the flush
  scf
  ret

; A paired Disk hears that LIVE_SAV
; did not load. Others fail as before.

.fail:
  pop hl         ; failed load set carry
  ld a,(LIVEFCB+6)
  ld d,a
  cp 'S'         ; Report a failed
  jr z,.sent     ; LIVE_SAV to Disk.
  scf
  ret

; B selects load or pop. The target
; owns vectors 1..6 across either
; operation, including a failed INIT.

swap:
  push bc
  ld bc,RES_TOP*256+TN_RES
  call TEC_SVC
  ld a,b
  pop bc
  ret c
  ld de,(LIVEBASE+SUP_TOP)
  sbc hl,de
  jr nz,.bad
  ld hl,LIVEBASE+SUP_GEN
  cp (hl)
  jr nz,.bad
  push de        ; checked top
  push bc
  inc hl         ; SUP_VEC follows
                 ; SUP_GEN
  ex de,hl
  ld hl,8
  ld bc,48
  ldir
  pop bc
  pop hl
  ld a,b
  or a
  jr nz,.go      ; only after load
  ld a,h
  cp HIGH(HDR)
  jr nz,.bad     ; child still held
  ld hl,LIVEEND+256
  ld de,LIVEFCB

.go:
  ld c,TN_RES
  call TEC_SVC
  ld (LIVEBASE+SUP_TOP),hl
  ld hl,LIVEBASE+SUP_GEN
  ld (hl),b
  inc hl         ; preserve carry for
                 ; caller
  ld de,8
  ld bc,48
  ldir           ; preserves carry
  ret

.bad:
  scf
  ret

%IF Tbug
DiskFile: DB    "TBUG_DSK"
SavFile:  DB    "TBUG_SAV"
DbgFile:  DB    "TBUG_DBG"
EdFile:   DB    "TBUG_ED "
%ELSE
DiskFile: DB    "LIVE_DSK"
SavFile:  DB    "LIVE_SAV"
DbgFile:  DB    "LIVE_DBG"
EdFile:   DB    "LIVE_ED "
%ENDIF
ToolId:   DB    "LIVFILE "
