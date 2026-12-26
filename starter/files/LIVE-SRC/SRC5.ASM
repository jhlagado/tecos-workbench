insShape:
  ld a,(insState)
  or a
  jr z,.start
  dec a
  jr z,.org
  dec a
  jr nz,insBad
  ld a,(ImKb)
  or a           ; instruction
  ret z
  cp $2B         ; label
  ret z
  cp 13          ; file end
  jr nz,insBad
  jr .next

.start:
  ld a,(ImKb)
  cp 12
  jr nz,insBad
  jr .next

.org:
  ld a,(ImKb)
  cp 8
  jr nz,insBad

.next:
  ld hl,insState
  inc (hl)
  ret

insBad:
  ld a,255
  ld (insState),a
  ret

; The count was read already. Both
; file records must name file zero.

insFile:
  ld a,(insState)
  inc a
  jp z,sSkip
  ld hl,(SEnd)
  ld a,l
  cp 4
  jr c,.bad
  ld hl,(SPos)
  ld a,l
  cp 3
  jr nz,.bad
  call sByte
  or a
  jp z,sSkip

.bad:
  call insBad
  jp sSkip

classify:
  ld a,(RichSrc)
  or a
  ret nz
  ld a,(Envelope)
  or a
  jr z,.first
  dec a
  jr z,.org
  dec a
  jp nz,rich
  ld a,(ImKb)
  cp 13
  jr z,.last
  cp 3
  ret c
  cp $2B
  ret z
  cp $2A
  ret z
  jp rich

.first:
  ld a,(OutBuf)
  sub 10
  cp 9
  jp nc,rich
  or a
  jr z,rich
  ld b,a
  add a,4
  ld hl,(OutBuf+1)
  ld de,12
  sbc hl,de
  jr nz,rich
  ld hl,OutBuf+3
  ld c,a
  ld a,(hl)
  or a
  jr nz,rich
  inc hl
  ld a,(hl)
  cp c
  jr nz,rich
  inc hl
  ld de,TgtName

.name:
  ld a,(de)
  cp (hl)
  jr nz,rich
  inc hl
  inc de
  djnz .name
  ld a,(OutBuf)
  cp 18
  jr z,.suffix
  ld a,(de)
  cp ' '
  jr nz,rich

.suffix:
  ld de,Suffix
  ld b,13

.match:
  ld a,(de)
  cp (hl)
  jr nz,rich
  inc hl
  inc de
  djnz .match

.org:
  ld hl,Envelope
  inc (hl)
  ret

.last:
  ld hl,(SEnd)
  ld de,4
  or a
  sbc hl,de
  jr nz,rich
  ld hl,(StLen)
  dec hl
  dec hl         ; count and file ID
  ld a,(StHigh)
  or h
  or l
  jr nz,rich

; Read the count and file ID, even
; across a record, then replay both
; from the buffer to the statement.

  call sByte
  ld c,a
  call sByte
  ld b,a
  ld hl,OutBuf
  ld (SPtr),hl
  ld (hl),c
  inc hl
  ld (hl),b
  ld hl,2
  ld (SPos),hl
  ld (StLen),hl
  ld a,l
  ld (SLeft),a
  ld a,b
  or c
  jr z,.org

rich:
  push af
  ld a,1
  ld (RichSrc),a
  pop af
  ret

; A creation leaves no project and
; fails LIVE. A save keeps the stopped
; session and reports Save failed.

lost:
  ld a,(ix+101)  ; image end, high
  or a
  jp z,failed
  jp ioErr
Count:    DW    0
Context:  DW    0
Ceiling:  DW    0
Action:   DB    0
Ask:      DB    "One RET at 0100     "
          DB    "Create project? Y/N "
Reserved: DB    "TEALIVLINREFSYM"
OldC:     DB    "X09"
OldT:     DB    "X10"

; A new session reserves the union.
; Old markers own X06 and Scratch.

AllFiles: DB    "X21X22X23X24X25X34X31"
          DB    "X35"
RamType:  DB    "X06"
Scratch:  DB    "X01X02X03X04"
Breaks:   DB    "X05"
Source:   DB    "X14"
Original: DB    "X11"
Copy:     DB    "X15"
          DB    "$$$"
NextC:    DB    "X07"
NextT:    DB    "X08",0
Run:      DB    "X12"
Txn:      DB    "X13",0

flags:
  ld hl,(Context)
  ld de,134
  add hl,de
  ret

; Keep the debugger's checked record
; as an optional final TBG section.
; The source comparison excludes it.

LastRec:  DW    0

header:
  ld de,ImFcb
  call imOpen
  ret c
  ld de,ImFcb
  ld c,F_SIZE
  call BDOS
  ld hl,(ImFcb+33)
  dec hl
  ld (LastRec),hl
  ld de,ImFcb
  ld bc,NmRec
  jp recRead

slot:
  ld l,a
  ld h,0
  add hl,hl
  add hl,hl
  add hl,hl
  ld de,NmRec+16
  add hl,de
  ret

unpack:
  ld hl,TbgType
  call header
  ret c
  ld a,(NmRec+12)
  dec a
  call slot
  ld a,(hl)
  cp $42
  jr nz,.plain
  push hl
  pop ix
  ld hl,(LastRec)
  dec hl
  ld (LastRec),hl
  ld a,(ix+2)
  cp l
  scf
  ret nz
  ld a,(ix+3)
  cp h
  scf
  ret nz
  ld a,(ix+4)
  cp 128
  scf
  ret nz
  ld a,(ix+1)
  or (ix+5)
  or (ix+6)
  or (ix+7)
  scf
  ret nz
  ld de,ImFcb
  ld bc,LineBuf
  call recRead
  ret c
  ld hl,(LineBuf)
  ld de,$014C
  or a
  sbc hl,de
  scf
  ret nz
  ld hl,NmRec+12
  dec (hl)
  ld a,(hl)
  call slot
  ld b,8
  call zeroB
  call wrOpen
  ret c
  ld bc,LineBuf
  call wrRec
  ret c
  ld hl,Breaks
  call wrClose
  ret c
  call flags
  inc hl
  ld (hl),1

.plain:
  call wrOpen
  ret c

.copy:
  ld hl,(SvRec)
  ld de,(LastRec)
  or a
  sbc hl,de
  jr z,.end
  add hl,de
  ld de,ImFcb
  ld bc,LineBuf
  call recRead
  ret c
  ld bc,LineBuf
  call wrRec
  ret c
  jr .copy

.end:
  ld bc,NmRec
  call wrRec
  ret c
  ld hl,Source
  jp wrClose

; Inspect the actual installed files
; before releasing either backup.

verify:
  ld hl,TbgType
  call header
  ret c
  ld hl,NmRec
  ld de,TbgHead
  ld b,5

.mark:
  ld a,(de)
  cp (hl)
  scf
  ret nz
  inc hl
  inc de
  djnz .mark
  ld hl,ComType
  ld de,ImFcb
  call imOpen
  ret c
  ld c,F_SIZE
  ld de,ImFcb
  call BDOS
  ld hl,(NmRec+8)
  ld de,$100
  or a
  sbc hl,de
  ret c
  ld (Count),hl
  ld de,127
  add hl,de
  add hl,hl
  ld a,(ImFcb+33)
  cp h
  scf
  ret nz
  ld hl,(ImFcb+34)
  ld a,h
  or l
  scf
  ret nz
  ld hl,0
  ld de,0

.rec:
  push hl
  push de
  ld bc,LineBuf
  ld de,ImFcb
  call recRead
  pop de
  pop hl
  ret c
  inc hl
  push hl
  ld hl,LineBuf
  ld b,128

.byte:
  ld a,(hl)
  inc hl
  add a,e
  ld e,a
  jr nc,.low
  inc d

.low:
  push hl
  ld hl,(Count)
  dec hl
  ld (Count),hl
  ld a,h
  or l
  pop hl
  jr z,.end
  djnz .byte
  pop hl
  jr .rec

.end:
  pop hl
  ld hl,(NmRec+10)
  or a
  sbc hl,de
  ret z
  scf
  ret

wOrder:
  ld a,(NmRec+12)
  cp 5
  ret nz
  ld hl,NmRec+16
  ld de,WKinds
  ld b,5

.order:
  ld a,(de)
  cp (hl)
  ret nz
  inc de
  push de
  ld de,8
  add hl,de
  pop de
  djnz .order
  ret

WKinds:   DB    4,3,5,1,2
