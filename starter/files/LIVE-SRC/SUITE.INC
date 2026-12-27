; A matched set. No C: writes until all
; names, lengths and sums agree and the
; operator confirms. Never use mend.
;
; .INS becomes .SET after installation.
; .SET -> .REV -> .BAK swaps the sets.
; .BAK -> .RVS -> .SET swaps back.
; A new .INS may coexist with the last
; .SET or .BAK until publication starts.

suiteRun:
  ld (Broken),a
%IF Suite == 2
  cp 'C'
  jp z,wipeLive
%ENDIF
  cp 'I'
  jr z,.go
  cp 'R'
  ld de,Use
  jp nz,fail

.go:
  call logName
  ld hl,SetExt
  call probe
  ld (State),hl
  ld hl,BackExt
  call probe
  call combine
  ld hl,RevExt
  call probe
  call combine
  ld hl,UndoExt
  call probe
  call combine
  ld hl,InsExt
  call probe
  ld (InFlight),hl
  ld a,h
  or l
  jr z,.state
  ld de,Record
  call loadLog   ; install in progress

.state:
  ld hl,(State)
  ld a,h
  or l
  jr z,.scan
  ld de,Prior
  call loadLog
  ld hl,(State)
  ld a,(hl)
  cp 'R'         ; .REV or .RVS
  jr nz,.scan
  ld hl,(InFlight)
  ld a,h
  or l
  jp nz,unsafe   ; two transactions

.scan:
  ld de,Checking
  call say
  ld hl,inspect
  call each
  ld hl,(InFlight)
  ld a,h
  or l
  jr z,.swap
  ld de,FinishQ
  call confirm
  jp publish

.swap:
  ld hl,StopMsg  ; new or resumed swap
  call onFail
  ld hl,(State)
  ld a,h
  or l
  jr z,.fresh
  ld a,(hl)
  cp 'R'
  jr nz,.fresh
  ld de,ResumeQ
  call confirm
  jp rotate

.fresh:
  ld a,($83)
  cp 'I'
  jp z,prepare
  ld hl,(State)
  ld a,h
  or l
  ld de,NoneMsg
  jp z,fail
  ld de,BackQ
  call confirm
  ld hl,(State)
  ld de,RevExt
  ld a,(hl)
  cp 'S'
  jr z,.begin
  ld de,UndoExt

.begin:
  ld (State),de
  call logName
  call rename

rotate:
  ld hl,turn
  call each
  call logName
  ld hl,(State)
  inc hl
  ld a,(hl)
  dec hl
  ld de,BackExt
  cp 'E'
  jr z,.end
  ld de,SetExt

.end:
  call rename
  ld de,BackMsg
  jp done

; Each member swaps independently. The
; log says which direction to finish.
; Flags 1 initial, 2 staged, 3 between
; renames, 4 complete.

turn:
  call marked
  cp 4
  ret z
  cp 1
  call z,stage
  jp swap

prepare:
  ld a,(Count)
  or a
  ld de,NoneMsg
  jp z,fail
  ld de,InstallQ
  call confirm
  ld hl,KeptMsg
  call onFail
  xor a
  ld (Broken),a  ; drop our copies only
  ld hl,copyNew
  call each
  call writeLog

publish:
  ld hl,StopMsg
  call onFail
  ld hl,(State)
  ld a,h
  or l
  jr z,.commit
  call logName
  call delSys

.commit:
  ld hl,commit
  call each
  call logName
  ld hl,InsExt
  ld de,SetExt
  call rename
  ld de,DoneMsg

done:
  call say
  jp 0

commit:
  call marked
  cp 4
  ret z
  jp putNew

dropCopy:
  ld hl,dropNew
  jp each

; Check the directory before opening.
; Searches need a full DMA buffer.

probe:
  push hl
  call safeName
  pop hl
  push hl
  call onC
  pop hl
  ret nz
  ld hl,0
  ret

safeName:
  push hl
  ld de,BufA
  ld c,26
  call BDOS
  pop hl
  jp locked

combine:
  ld a,h
  or l
  ret z
  ld de,(State)
  ld a,d
  or e
  jp nz,unsafe
  ld (State),hl
  ret

logName:
  push hl
  ld hl,Journal
  ld (Entry),hl
  pop hl
  ret

; Three triples per member record the
; retired, installed and local files.
; A triple is the record count (0 for
; 256) and a nonzero rolling checksum.
; All zero means absent.

inspect:
  ld hl,0
  ld de,Own
  call measure
  ld hl,OldType
  ld de,Old
  call measure
  ld hl,NewType
  ld de,New
  call measure
  ld hl,SwpType
  ld de,Swp
  call measure
  ld hl,(Flag)
  ld de,Flags
  or a
  sbc hl,de
  ld c,l
  ld b,h
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,bc      ; nine per member
  push hl
  ld de,Record+12
  add hl,de
  ld (Row),hl
  pop hl
  ld de,Prior+15
  add hl,de
  ld (PairAt),hl
  ld hl,(State)
  ld a,h
  or l
  jr z,.first
  ld a,(hl)
  cp 'B'         ; .BAK or .RVS
  jr z,.reverse
  cp 'S'
  jr z,.forward
  inc hl
  ld a,(hl)
  cp 'V'
  jr z,.reverse

.forward:
  ld hl,(PairAt)
  ld de,Before
  ld bc,6
  ldir
  jr .prior

.reverse:
  ld hl,(PairAt)
  ld de,After
  call triple
  ld de,Before
  call triple

.prior:
  ld hl,(State)
  ld a,(hl)
  cp 'R'
  jp z,swapping
  jr .normal

.first:
  ld hl,Blank
  ld de,Before
  call triple
  ld hl,Own
  ld de,After
  call triple

.normal:
  ld hl,Swp
  call absent
  ld hl,(InFlight)
  ld a,h
  or l
  jp nz,inPlace
  call current
  ld hl,New
  call absent
  ld a,($83)
  cp 'I'
  jp nz,initial
  ld de,(Row)
  ld hl,Before
  ld bc,6
  ldir
  push de
  xor a
  ld de,FcbA
  call ownName
  call single
  xor a
  ld de,FcbA
  call ownName
  call open
  jp z,missing
  pop de
  call digest
  call changed
  jp initial

current:
  ld hl,Old
  ld de,Before
  call match
  ld hl,Own
  ld de,After
  jp require

; Before removing a previous manifest,
; both records must agree on the pair.
; A completed member has no NEW and
; must already hold both expected files.

inPlace:
  ld hl,(State)
  ld a,h
  or l
  jr z,.alone
  call current
  ld hl,(Row)
  ld de,Before
  call match
  call match
  ld de,New
  call require
  jp initial

.alone:
  ld hl,(Row)
  ld de,Retired
  ld bc,9
  ldir
  ld hl,New
  call empty
  jp z,complete
  ld hl,New
  ld de,After
  call require
  ld hl,Own
  call empty
  jp z,between
  ld hl,Own
  ld de,Before
  call require
  ld hl,Old
  call empty
  jp z,initial
  ld hl,Old
  ld de,Retired
  call match
  jp initial

swapping:
  ld hl,New
  call absent
  ld hl,Swp
  call empty
  jr nz,.stage
  ld hl,Own
  ld de,After
  call equal
  jp nz,complete
  call current
  jp initial

.stage:
  ld hl,Swp
  ld de,Before
  call require
  ld hl,Own
  call empty
  jr z,.middle
  ld hl,Own
  ld de,After
  call require
  ld hl,Old
  call absent
  ld a,2
  jp setMark

.middle:
  ld hl,Old
  ld de,After
  call require
  ld a,3
  jp setMark

between:
  ld hl,Old
  ld de,Before
  call require

initial:
  ld a,1
  jp setMark

complete:
  ld hl,Swp
  call empty
  jp nz,unsafe
  ld hl,(State)
  ld a,h
  or l
  jr z,.install
  ld hl,Own
  ld de,Before
  call require
  ld hl,Old
  ld de,After
  call require
  jr .ok

.install:
  call current

.ok:
  ld a,4
  jp setMark

triple:
  ld bc,3
  ldir
  ret

empty:
  push hl
  ld a,(hl)
  inc hl
  or (hl)
  inc hl
  or (hl)
  pop hl
  ret

absent:
  call empty
  ret z
  jp unsafe

require:
  call empty
  jp z,missing

match:
  call equal
  ret z

unsafe:
  ld de,BadSet
  jp fail

missing:
  call putName
  ld de,LostMsg
  jp fail

equal:
  ld b,3
bytesEq:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz bytesEq
  ret

; HL type on C:, DE destination triple.

measure:
  push de
  call tryFile
  pop de
  jr nz,digest
  ld hl,Blank
  jp triple

tryFile:
  push hl
  call safeName
  pop hl
  jp onC

; Read all records. Reject empty files.
; CRC-16 over whole records, including
; padding. Zero maps to one, reserving
; a zero triple for an absent file.

digest:
  push de
  ld hl,1
  ld (Sum),hl
  ld hl,0
  ld (Length),hl

.next:
  ld hl,BufA
  ld de,FcbA
  call read
  jr nz,.end
  ld hl,(Length)
  inc hl
  ld (Length),hl
  ld hl,BufA
  ld b,128
  call checksum
  jr .next

.end:
  pop de
  ld hl,(Length)
  ld a,h
  or l
  jp z,missing
  ld a,l
  ld (de),a
  inc de
  ld hl,(Sum)
  ld a,h
  or l
  jr nz,.save
  inc hl

.save:
  ld a,l
  ld (de),a
  inc de
  ld a,h
  ld (de),a
  ret

checksum:
  ld de,(Sum)
.loop:
  ld a,(hl)
  inc hl
  xor d
  ld d,a
  ld c,8
.bit:
  sla e
  rl d
  jr nc,.next
  ld a,d
  xor $10
  ld d,a
  ld a,e
  xor $21
  ld e,a
.next:
  dec c
  jr nz,.bit
  djnz .loop
  ld (Sum),de
  ret

; One record. Header names this format
; and suite. Verify the final word and
; insist on EOF after the first record.

loadLog:
  push de
  call onC
  jp z,unsafe
  pop hl
  push hl
  ld de,FcbA
  call read
  jp nz,unsafe
  ld hl,BufA
  ld de,FcbA
  call read
  jp z,unsafe
  pop hl
  push hl
  ld de,Header
  ld b,12
  call bytesEq
  jp nz,unsafe
  pop hl
  call seal
  ld a,(hl)
  cp e
  jp nz,unsafe
  inc hl
  ld a,(hl)
  cp d
  jp nz,unsafe
  ret

seal:
  ld de,1
  ld (Sum),de
  ld b,126
  jp checksum

writeLog:
  call logName
  ld hl,Record
  call seal
  ld (hl),e
  inc hl
  ld (hl),d
  ld a,SYSDRV
  ld de,FcbA
  ld hl,InsExt
  call typeName
  ld c,22
  call file
  jp z,broke
  ld de,Record
  ld c,26
  call BDOS
  ld de,FcbA
  ld c,21
  call BDOS
  or a
  jr nz,.full
  ld de,FcbA
  ld c,16
  call file
  jp z,broke
  ld a,1
  ld (Broken),a  ; keep pending set
  call flush
  ld hl,InsExt
  ld de,Prior
  call loadLog
  ld hl,Record
  ld de,Prior
  ld b,128
  call bytesEq
  jp nz,unsafe
  ret

.full:
  ld hl,InsExt
  call delSys
  ld hl,FullMsg
  call onFail
  jp broke

; DE follows an 11-byte name. Preserve
; its original stem except for a second
; type sharing the same program name.

alias:
  push de
  ld hl,$FFFD
  add hl,de
  ld a,(hl)
  cp 'H'
  jr z,.suffix
  cp 'R'
  jr nz,.done

.suffix:
  dec hl
  dec hl
  dec hl
  dec hl
  ld (hl),'_'
  inc hl
  ld (hl),a

.done:
  pop de
  ret

%IF Suite == 2
; Preserve HELLO and all user projects.
; Only the named outputs and assembler
; scratch files belong to CLEAN.

wipeLive:
  ld de,CleanQ
  call ask
  ld hl,DelMsg
  call onFail
  ld hl,Files
  call remove
  ld hl,Scratch
  call remove
  ld hl,SetName
  ld (Entry),hl
  call delHere
  ld de,GoneMsg
  jp done

remove:
  ld a,(hl)
  or a
  ret z
  push hl
  ld (Entry),hl
  xor a
  ld de,FcbA
  call ownName
  call delete
  pop hl
  ld bc,11
  add hl,bc
  jr remove

CleanQ:   DB    "Clean LIVE builds?",CR,LF
          DB    "Enter: yes  Esc: no$"
%ENDIF

InstallQ: DB    "Install whole set?",CR,LF
          DB    "Enter: yes  Esc: no$"
FinishQ:  DB    "Finish install?",CR,LF
          DB    "Enter: yes  Esc: no$"
BadSet:   DB    "Check SYSTEM files",CR,LF
          DB    "See README.TXT$"
LostMsg:  DB    CR,LF,"Missing or empty$"
InsExt:   DB    "INS"
SetExt:   DB    "SET"
BackExt:  DB    "BAK"
RevExt:   DB    "REV"
UndoExt:  DB    "RVS"
Blank:    DB    0,0,0
Header:   DB    "TECOS SET",1,Suite,0
Record:   DB    "TECOS SET",1,Suite,0
          DS    116
Prior:    DS    128
State:    DW    0
InFlight: DW    0
Row:      DW    0
PairAt:   DW    0
Sum:      DW    0
Length:   DW    0
Own:      DS    3
Old:      DS    3
New:      DS    3
Swp:      DS    3
Retired:  DS    3
Before:   DS    3
After:    DS    3
