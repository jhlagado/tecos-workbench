entry:
  push ix
  pop hl
  ld (Context),hl
  dec h
  ld (Ceiling),hl
  ld hl,WkBase
  ld e,(ix+0)
  ld d,(ix+1)
  or a
  sbc hl,de
  ld a,0
  ret c
  ld (CcpSp),sp
  ld sp,StackTop
  call operate
%IF Tbug
  or a
  jr nz,.return
  ld hl,(WhyPtr)
  ld a,h
  or l
  jr z,.return
  ld a,(hl)      ; empty BDOS string
  cp '$'
  ld a,0         ; generic failure
  jr z,.return
  ld de,(Context)
  ld e,136
  ld bc,32
  ldir
  ld a,'!'
.return:
%ENDIF
  push af
  ld de,$80
  ld c,F_DMA
  call BDOS
  pop af
  ld sp,(CcpSp)
  ret

; The supervisor passes LIVEBASE at
; a page boundary. Session fields
; below 256 share the same high byte.

operate:
  ld hl,(Context)
  ld l,92
  ld de,TgtName
  ld bc,8
  ldir
  ld l,102
  ex de,hl
  ld hl,Names
  ld bc,17
  ldir
  ex de,hl
  ld l,133
  ld a,(hl)
  cp 'O'
  jp z,opening

; Follow the active file set on
; every return from the debugger.

  push af
  bit 1,(ix+120)
  call nz,otherSet
  pop af
  cp 'S'         ; LIVE_SAV did not load
  jp z,lost
  cp 'Q'

; A normal return already released
; X06. The final scan still checks it.

  ld hl,Scratch
  jp z,finSet
  cp 'U'         ; discard from Edit
  jr z,.load
  cp 'R'         ; reload from Debug
  jp nz,badPair

.load:
  ld a,'R'
  ld hl,Loading

; Borrow the Debug row buffer and
; one byte above it for TN_LSAV.
; The supervisor stack is idle until
; this service returns the panel.

.start:

diskBusy:
  ld (Action),a
  ld de,(SpinRow)
  ld a,d
  or e
  jr nz,.lent
  push hl
  ld b,0
  call .panel
  pop hl
  jr nc,.show
  ld a,(Action)
  or a
  jp nz,ioErr
  scf
  ret

.show:
  ld (SpinRow),hl
  ld bc,$0302
  call $BF40

.lent:
  call .job
  push af
  ld hl,0
  ld (SpinRow),hl
  ld b,1
  call .panel
  pop af
  ret

.panel:
DkPanel   EQU   $
  ld hl,(Context)
  ld l,136
  ld c,27
  jp $BF40

.job:
  ld a,(Action)
  or a
  jp z,readPair
  jp reload

; Advance every 16 successful records.
; recIo promises only zero and NC here.
; Tick at the next call.

spinNow:
  ld hl,SpinN
  ld a,(hl)
  or 15
  ld (hl),a

spinDisk:
  ld hl,(SpinRow)
  ld a,h
  or l
  ret z
  ld a,(SpinN)
  inc a
  ld (SpinN),a
  and 15
  ret nz
  push hl
  ld a,(SpinN)
  rrca
  rrca
  rrca
  rrca
  and 3
  ld e,a
  ld d,0
  ld hl,Spokes
  add hl,de
  ld a,(hl)
  pop hl
  push hl
  ld de,19
  add hl,de
  ld (hl),a
  pop hl
  ld bc,$0302
  jp $BF40
SpinRow:  DW    0
SpinN:    DB    0
Spokes:   DB    "|/-/"

Loading:  DB    "Loading project...  "
Loaded:   DB    "DEBUG Project loaded"
NoSave:   DB    "Save failed         "
NoLoad:   DB    "Load failed         "

; Use the message row across the
; handoff. Debug consumes the length
; once. Edit checks for a failed read.

report:
  push hl
  ld hl,(Context)
  ld l,132
  ld (hl),20
  ld de,459-132
  add hl,de
  ex de,hl
  pop hl
  ld bc,20
  ldir
  ld a,'N'
  ret

opening:
  call pickSet
  call clrFlags
  ld hl,Loading
  call borrow
  call resume
  jr c,opBad
  call vacant
  jr z,opBad
  call wrOpen
  jr c,opBad
  call lbZero
  ld hl,PairId
  ld de,LineBuf
  ld bc,16
  ldir
  ld a,2         ; owns both sets
  ld (de),a
  ld bc,LineBuf
  call wrRec
  jr c,opFail
  ld hl,Run
  call wrClose
  jr c,opFail
  jr openCom

; Lend the panel to row HL as diskBusy
; does. Without a snapshot no row.

borrow:
  push hl
  ld b,0
  call DkPanel
  pop hl
  ret c
  ld (SpinRow),hl
  ld bc,$0302
  jp $BF40

; Exits before diskBusy return the
; panel first.

opNew:
  call unborrow
  jp create

opFail:
  call finish

opBad:
  call unborrow
  xor a
  ret

unborrow:
  ld hl,(SpinRow)
  ld a,h
  or l
  ret z
  ld hl,0
  ld (SpinRow),hl
  ld b,1
  jp DkPanel

; One directory pass for NAME.???
; including system entries. Z means
; the project stem has a conflict.

vacant:
  ld de,LineBuf
  ld c,F_DMA
  call BDOS
  ld de,TmpFcb
  ld hl,AnyExt
  call mkFcb
  ld c,17        ; search first

.seek:
  call BDOS
  inc a
  jr nz,.entry
  inc a          ; NZ, no conflicts
  ret

.entry:
  dec a
  rrca           ; slot times 32
  rrca
  rrca
  ld l,a
  ld h,0
  ld de,LineBuf+9
  add hl,de
  ld de,Reserved

.type:
  push hl
  ld b,3

.byte:
  ld a,(de)
  xor (hl)
  and $7F        ; ignore attributes
  jr nz,.miss
  inc de
  inc hl
  djnz .byte
  pop hl
  ret            ; Z, reserved

.miss:
  inc de
  djnz .miss
  pop hl
  ld a,(de)
  or a
  jr nz,.type
  ld c,18        ; search next
  jr .seek
AnyExt:   DB    "???"

openCom:
  ld hl,ComType
  ld de,TmpFcb
  call imOpen
  jr c,opNew
  xor a          ; retain opening
                 ; diagnostics
  ld hl,Loading
  call diskBusy
  jp c,failed
  jr fresh

readPair:
  ld hl,FreshEnd
  ld b,6
  call zeroB
  ld a,1
  ld (FreshTbl),a
  call imMain
  push af
  xor a
  ld (FreshTbl),a
  pop af
  ex de,hl
  ld hl,Made
  or a
  sbc hl,de
  jp nz,rawDone
  call unpack
  ret c
  call flags
  ld (hl),2
  ld a,(insState)
  cp 3
  jr nz,.route
  push hl
  call wOrder
  pop hl
  jr nz,.route
  set 3,(hl)

.route:
  ld a,(Envelope)
  xor 3
  ret nz
  ld a,(RichSrc)
  or a
  ret nz
  ld a,(NmRec+5)
  or a
  ret nz
  ld a,(NmRec+12)
  xor 5
  ret nz
  ld a,(NmRec+24)
  xor 3
  ret nz
  ld de,(NmRec+28)
  ld a,d
  or e
  ret nz
  ld de,(NmRec+30)
  ld a,d
  or e
  ret nz
  ld de,(ImLen)
  ld a,d
  cp 32
  jr c,.plain

; Larger plain images need workspace
; above the image for the slot map,
; names and index. At most 255 names.

  ld a,(NmN+1)
  or a
  ret nz
  ld a,d
  cp 65
  ret nc

.plain:
  or a           ; Clear carry on
                 ; success.
  ld (hl),3
  ret

fresh:
  xor a          ; clear stop, end and
                 ; flags
  ld ix,(Context)
  ld (ix+55),a
  ld (ix+100),a
  ld (ix+101),a
  ld hl,131
  push ix
  pop de
  add hl,de
  ld (hl),a
  inc hl
  ld (hl),a
%IF Tbug
  push hl
  ld hl,PanelOff
  add hl,de
  ld (hl),a
  inc hl
  ld (hl),a
  pop hl
%ENDIF
  ld de,217-132
  add hl,de
  ld a,(CoGood)
  ld (hl),a      ; the copy and its sum
  inc hl
  ld de,(CoCrc)
  ld (hl),e
  inc hl
  ld (hl),d
  ld a,'N'
  ret

failed:
  call finish

badPair:
  xor a
  ret

finish:
  ld hl,RamType

finSet:
  push hl
  call rollback
  pop hl
  ld a,0         ; keep carry for resume
  ret c

; Normal exits have one active set.

  call eraseSet

endRun:

; Retain ownership when any working
; file survives an attempted erase.

  call vacant
  jr z,donePair
  ld hl,Run
  call erase

donePair:
  or a
  ld a,'D'
  ret

; At the prompt DE explains the
; failure before the supervisor
; returns its error. During reload
; leave the guest console alone.

%IF Tbug
WhyPtr:   DW    0
%ENDIF
pairWhy:
  ld a,(Action)
  or a
  jr nz,.done
%IF Tbug
  ld (WhyPtr),de
%ELSE
  ld c,9
  call BDOS
%ENDIF

.done:
  scf
  ret

create:
  ld hl,ComType
  call rawFind
  jr nz,.present
  ld hl,TbgType
  call rawFind
%IF Tbug
  jr nz,.present
  ld hl,AsmType
  call rawFind
%ENDIF
  jr z,.offer
%IF Tbug
  call finish
  ld a,'A'
  ret
%ENDIF

.present:
  ld de,NoImage
  call pairWhy
  jr failed

.offer:

; Share LineBuf while no file is open.
; The key scan needs eight bytes and
; the saved LCD uses the following 81.

  ld b,0
  call .panel
  jr c,failed
  call .prompt
  push af
  ld b,1
  call .panel
  pop bc         ; B holds the answer.
  jr c,failed
  ld a,b
  or a
  jr z,finish
  ld hl,$100
  ld (ImOrg),hl
  ld hl,128
  ld (ImCap),hl
  call imNew
  jr c,failed
  call seed
%IF Tbug
  jp c,failed
%ELSE
  jr c,failed
%ENDIF
  ld a,'C'       ; LIVE_SAV publishes it
  ret

.panel:
  ld hl,LineBuf+8
  ld c,27        ; TN_LSAV
  jp $BF40

.prompt:
  ld hl,TgtName
  ld de,Ask
  ld bc,8
  ldir
%IF Tbug
  ld c,0
  call $BF40
  ld a,l
  cp 32
  jr nz,.local
  ld hl,Ask
  ld de,$0904
  ld bc,20*256+31
  call $BF40
  jr c,.cancel
  ld hl,Ask+20
  ld de,$0A04
  ld bc,20*256+31
  call $BF40
  jr c,.cancel
  ld c,11
  call BDOS
  jr .release
.local:
%ENDIF
  ld hl,Ask
  ld bc,$0202
  call $BF40     ; advance by one row
  jr c,.cancel
  ld b,3         ; TN_LCD keeps C
  call $BF40
  jr c,.cancel

.release:
  ld hl,LineBuf
  ld c,6
  call $BF40
  ld a,(LineBuf+1)
  bit 2,a
  jr nz,.release

.wait:
  ld hl,LineBuf
  ld c,6
  call $BF40
  ld a,(LineBuf+6)
  bit 1,a
  jr nz,.cancel
  ld a,(LineBuf+1)
  bit 4,a
  jr nz,.cancel
  bit 2,a
  jr z,.wait
  ret

.cancel:
  xor a
  ret

; A new COM can always return to CCP.

%IF Tbug
AsmType:  DB    "ASM"
%ENDIF
seed:
  call pjLoad
  ret c
  ld (AsSp),sp
  xor a
  ld (VwEd),a
  ld (AsKind),a
  ld (AsDefK),a
  ld (AsRefN),a
  ld hl,NONE
  ld (EdDefId),hl
  ld hl,1
  ld (ImLen),hl
  call psInit
  ld hl,$100
  ld (hl),$C9    ; first RET
  ld a,1
  call imAdd
  ret c
  call psFinish
  ret c
  jp pjSave

ioErr:
  ld a,(Action)
  ld hl,NoLoad
  cp 'R'
  jr z,diskBack
  ld hl,NoSave

diskBack:
  push hl
  ld hl,RamType
  call erase
  pop hl
  jp report

snapshot:

fullRam:
  ld hl,(Ceiling)
  ld de,RamTail
  or a
  sbc hl,de
  ret c
  call wrOpen
  ret c
  ld hl,$100
  ld de,RamFast
  ld bc,RamSize
  ldir
  ld hl,RamBits
  ld b,64        ; up to 512 records
  call zeroB
  call ramStart

.scan:
  ld hl,(RamAt)
  ld b,128
  xor a

.zero:
  or (hl)
  jr nz,.keep
  inc hl
  djnz .zero
  jr .next

.keep:
  ld hl,(RamMark)
  ld a,(RamMask)
  or (hl)
  ld (hl),a
  ld bc,(RamAt)
  call wrRec
  ret c

.next:
  call ramNext
  jr nz,.scan
  ld hl,RamType
  jp wrClose

restore:

; Restart the full restore once after
; an I/O failure. The map is intact.

  call ramRead
  ret nc

ramRead:
  ld hl,RamType
  ld de,TmpFcb
  call imOpen
  ret c
  ld hl,RamFast
  ld de,$100
  ld bc,RamSize
  ldir
  call ramStart
  ld hl,0
  ld (RamRec),hl

.read:
  ld hl,(RamMark)
  ld a,(RamMask)
  and (hl)
  ld hl,(RamAt)
  jr z,.zero
  ld b,h
  ld c,l
  ld hl,(RamRec)
  ld de,TmpFcb
  call recRead
  ret c
  ld hl,(RamRec)
  inc hl
  ld (RamRec),hl
  jr .next

.zero:
  ld b,128
  call zeroB

.next:
  call ramNext
  jr nz,.read
  ret

ramStart:
  ld hl,RamTail
  ld (RamAt),hl
  ld hl,RamBits
  ld (RamMark),hl
  ld a,1
  ld (RamMask),a
  ret

; Z when the page-aligned ceiling is
; reached. Retain the map for retry.

ramNext:
  ld a,(RamMask)
  rlca
  ld (RamMask),a
  jr nc,.advance
  ld hl,(RamMark)
  inc hl
  ld (RamMark),hl

.advance:
  ld hl,(RamAt)
  ld de,128
  add hl,de
  ld (RamAt),hl
  ld a,(Ceiling+1)
  cp h
  ret

RamAt:    DW    0
RamMark:  DW    0
RamRec:   DW    0
RamMask:  DB    0
RamBits:  DS    64
RamSize   EQU   12*256
RamTail   EQU   $100+RamSize

%INCLUDE "dksets.asm"
