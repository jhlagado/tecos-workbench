; X01-05, X14 and X11 alternate
; with X21-25, X34 and X31. Only
; publish the switch after import.

otherSet:
  ld hl,Scratch+1
  ld de,AllFiles+1
%IF Tbug
  ld b,9
%ELSE
  ld b,8
%ENDIF

.flip:
  ld a,(hl)
  ld (de),a      ; keep both sets
                 ; visible
  xor 2
  ld (hl),a
  inc hl
  inc hl
  inc hl
  inc de
  inc de
  inc de
  djnz .flip
  ret

pickSet:
  ld hl,(Context)
  ld l,119
  ex de,hl
  ld hl,Types
  ld bc,12
  ldir
  ret

clrFlags:
  call flags
  xor a
  ld (hl),a
  inc hl
  ld (hl),a
  ret

; The incoming map can use any part
; of guest RAM. Keep the old files,
; CPU stop and flags until it passes.

reload:
  call rollback
  jp c,badPair
  call fullRam
  jp c,ioErr
  call flags
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld a,e
  ld (RawPrev),a
  push de
  call clrFlags
  call otherSet
  call readPair
  jr c,.undo
  pop de
  call pickSet
  call otherSet
  call cleanup
  call fresh
  ld hl,Loaded
  jp report

.undo:
  call flags     ; uses DE for offset
  pop de         ; saved pair flags
  ld (hl),e
  inc hl
  ld (hl),d
  call restore
  jp c,badPair
  call cleanup
  jp ioErr

Reading:  DB    0

; X12 marks a live session. X13 is
; the same marker during replacement.
; Complete or undo before discarding
; any scratch or touching the guest.

resume:
  call rollback
  ret c
  ld hl,Run
  call owned
  ret c
  ret z
  ld a,(LineBuf+16)
  cp 2
  jp nz,finish

; Reset can interrupt a reload
; with both sets still on disk.

  ld hl,OldC     ; include stale backups
  call eraseSet
  jp endRun

owned:
  ld de,ImFcb
  call imOpen
  jr nc,.found
  xor a
  ret

.found:
  ld de,ImFcb
  ld hl,0
  ld bc,LineBuf
  call recRead
  ret c
  ld de,PairId
  ld hl,LineBuf
  ld b,16

.byte:
  ld a,(de)
  cp (hl)
  scf
  ret nz
  inc hl
  inc de
  djnz .byte
  or 1
  ret

rollback:
  ld hl,Txn
  call owned
  ret c
  ret z
  ld hl,NextT
  ld de,TmpFcb
  call imOpen
  jr c,.complete
  ld hl,NextC
  ld de,TmpFcb
  call imOpen
  jr nc,.prior
  ld hl,ComType
  ld de,NextC
  call move
  ret c

.prior:
  ld hl,OldC
  ld de,ComType
  call moveIf
  ret c
  ld hl,OldT
  ld de,TbgType
  call moveIf
  ret c
  jr .clear

.complete:
  call verify
  ret c
  ld hl,OldC
  call erase
  ld hl,OldT
  call erase

.clear:
  ld hl,Txn
  ld de,Run
  jr move

moveIf:
  push hl
  push de
  ld de,TmpFcb
  call imOpen
  pop de
  pop hl
  jr nc,move
  or a
  ret

move:
  push de
  ld de,RenFcb
  call mkFcb
  pop hl
  ld de,TmpFcb
  call mkFcb
  ld hl,TmpFcb
  ld de,RenFcb+16
  ld bc,12
  ldir
  ld de,RenFcb
  ld c,F_REN
  call BDOS
  inc a
  scf
  ret z
  or a
  ret

cleanup:
  ld hl,RamType

eraseSet:

.next:
  push hl
  call erase
  pop hl
  ld de,3
  add hl,de
  ld a,(hl)
  or a
  jr nz,.next
  ret

erase:
  ld de,TmpFcb
  call mkFcb
  call spinNow
  ld de,TmpFcb
  ld c,F_DEL
  jp BDOS

Names:    DB    "TBUG    TEA     ",0

; Search all extents, even when the
; first extent cannot be opened.
; HL points at the type. Z if absent.

rawFind:
  push hl
  ld de,LineBuf
  ld c,F_DMA
  call BDOS
  pop hl
  ld de,TmpFcb
  call mkFcb
  ld a,'?'
  ld (TmpFcb+12),a
  ld c,17
  call BDOS
  inc a
  ret

; Only a missing file gets here.
; Reload of a paired project must
; still find its original companion.

RawPrev:  DB    0
RawOk:    DB    0
RawSize:  DB    "COM exceeds 16384 byt"
          DB    "es"
          DB    13,10,"$"

rawCom:
  ld a,(Action)
  or a
  jr z,.search
  ld a,(RawPrev)
  bit 2,a
  ld hl,NoMeta
  ret z

.search:
  ld hl,TbgType
  call rawFind
  ld hl,NoMeta
  ret nz
  ld hl,ComType
  call imgOpen
  ld hl,NoImage
  ret c
  ld de,ImFcb
  ld c,F_SIZE
  call BDOS
  ld hl,(ImFcb+34)
  ld a,h
  or l
  ld hl,RawSize
  ret nz
  ld a,(ImFcb+33)
  cp 129         ; Up to 16 KiB.
  ret nc
  or a
  ld hl,NoImage
  ret z
  ld h,a
  ld l,0
  srl h
  rr l           ; Records times 128.
  ld (ImLen),hl
  ex de,hl
  ld hl,(Ceiling)
  dec h
  or a
  sbc hl,de
  ld hl,NoRoom
  ret c

; Set up the same private files as an
; import with no names or expressions.

  ld hl,$100
  ld (ImOrg),hl
  ld hl,256
  ld (ImCap),hl
  ld hl,0
  ld (ImNames),hl
  ld (NmN),hl
  ld hl,XCode
  ld (XOut),hl
  call imNew
  jr c,.fail
  call pjLoad
  jr c,.fail
  call btClear
  ld hl,NoRoom
  ret c
  call psInit
  call rawRows
  jr c,.fail
  call psFinish
  jr c,.fail
  call btSave
  call xtWrite
  jr c,.fail
  call cFlush
  ld a,(CErr)
  or a
  jr nz,.fail

; imgLoad repeats the size check before
; the first transfer to guest RAM.

  ld hl,ComType
  call imgOpen
  ld hl,NoImage
  ret c
  call imgLoad
  ld hl,NoImage
  ret c
  ld a,1
  ld (RcOk),a
  call pjSave
  ld hl,RawOk
  ret nc

.fail:
  ld hl,NoMake
  ret

; A single byte per row on small files.
; Use four per row from 8 KiB so both
; the line index and export tables fit.
; Every CP/M record is divisible by
; four.

rawRows:
  ld (AsSp),sp
  xor a
  ld (VwEd),a
  ld (AsRefN),a
  ld (AsDefK),a
  inc a
  ld (AsKind),a
  ld hl,NONE
  ld (EdDefId),hl

.next:
  ld a,(ImLen+1)
  cp 32
  ld a,1
  jr c,.add
  ld a,4

.add:
  call imAdd
  ret c
  ld hl,(ImLen)
  ld de,(PjLen)
  or a
  sbc hl,de
  ret c
  jr nz,.next
  ret

; readPair has cleared FreshTbl.
; DE holds the diagnostic or RawOk.

rawDone:
  ld hl,RawOk
  or a
  sbc hl,de
  jp nz,pairWhy
  call flags
  ld (hl),7      ; Plain, active, raw.
  or a
  ret

RichSrc:  DB    0
Envelope: DB    0
Suffix:   DB    ".ASM",0
          DB    8,8,0,0,0,$21,0,1

; The exporter starts with NAME.ASM,
; no path and ORG 0100. Both records
; fit in the first statement buffer.
; Structural editing requires one file,
; ORG, instructions and label rows.
; Keep reading other projects normally.
; With rows <=16 bytes, 32 rows use
; at most 512 bytes plus the envelope.
; 9216 rows fit the 560 index marks.

insState: DB    0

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
Ask:      DB    "         RET at 0100"
          DB    "Create project?Enter"
Reserved: DB    "TEALIVLINREFSYM"
OldC:     DB    "X09"
OldT:     DB    "X10"

; A new session reserves the union.
; Old markers own X06 and Scratch.

AllFiles: DB    "X21X22X23X24X25X34X31"
%IF Tbug
          DB    "X35X36"
%ELSE
          DB    "X35"
%ENDIF
RamType:  DB    "X06"
Scratch:  DB    "X01X02X03X04"
Breaks:   DB    "X05"
Source:   DB    "X14"
Original: DB    "X11"
Copy:     DB    "X15"
%IF Tbug
Notes:    DB    "X16"
%ENDIF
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