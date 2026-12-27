; Stage a single output, or all four
; banks and the Editor, before touching
; the old files. Each entry is a name
; followed by a byte of rename flags.
; Keep .LVO backups through the last
; replacement. A backup left after an
; interrupted swap needs inspection.

stage:
  ld de,(Cursor)
  ld bc,11
  ldir
  ld hl,DiskMsg
  ld (Reason),hl
  ld hl,Backup
  call exists
  jp nz,held
  ld hl,Final
  call exists
  jr z,.temp
  ld hl,(Cursor)
  ld de,11
  add hl,de
  ld (hl),1      ; original present

.temp:
  ld hl,Work
  call exists
  jr z,.make
  ld hl,Work
  call erase

.make:
  ld hl,Work
  call select
  ld c,22
  call file
  inc a
  jp z,failed
  ret

; Use the current stem with the type
; at HL. Final means its original type.

select:
  push hl
  ld hl,(Cursor)
  call name
  pop hl

suffix:
  ld a,(hl)
  or a
  jr nz,.copy
  ld hl,(Cursor)
  ld de,8
  add hl,de      ; original type

.copy:
  ld de,Fcb+9
  ld bc,3
  ldir
  ret

exists:
  call select
  ld c,15
  call file
  inc a
  ret z
  ld a,(Fcb+9)
  rlca
  jp c,locked
  ld c,16
  call file
  inc a
  jp z,failed
  ld c,35        ; one directory entry
  call file
  ld a,(Fcb+35)
  or a
  jp nz,held
  ld hl,(Fcb+33)
  ld de,257      ; at most 32 KiB
  or a
  sbc hl,de
  jp nc,held
  ld a,1
  or a
  ret

erase:
  call select
  ld c,19
  call file
  inc a
  jp z,failed
  ret

; Rename HL to DE. Leave Z on failure.

rename:
  push hl
  ex de,hl
  call select
  ld hl,Fcb+1
  ld de,Fcb+17
  ld bc,11
  ldir
  pop hl
  call suffix
  ld c,23
  call file
  inc a
  ret

advance:
  ld hl,(Cursor)
  ld de,12
  add hl,de
  ld (Cursor),hl
  ret

flags:
  ld hl,(Cursor)
  ld de,11
  add hl,de
  ret

commit:
  ld hl,DiskMsg  ; rename or rollback
  ld (Reason),hl
  ld hl,Queue
  ld (Cursor),hl

.next:
  ld a,(hl)
  or a
  jr z,.clean
  call flags
  bit 0,(hl)
  jr z,.place
  ld hl,Final
  ld de,Backup
  call rename
  jr z,undo
  call flags
  set 1,(hl)     ; old file moved

.place:
  ld hl,Work
  ld de,Final
  call rename
  jr z,undo
  call flags
  set 2,(hl)     ; new file placed
  call advance
  jr .next

.clean:
  ld hl,HoldMsg  ; backups may remain
  ld (Reason),hl
  ld hl,Queue
  ld (Cursor),hl

.drop:
  ld a,(hl)
  or a
  jp z,0
  call flags
  bit 1,(hl)
  jr z,.more
  ld hl,Backup
  call erase

.more:
  call advance
  jr .drop

; Reverse the successful renames. Stop
; if the disk cannot restore a name,
; leaving remaining backups intact.

undo:
  call flags
  bit 2,(hl)
  jr z,.old
  ld hl,Final
  ld de,Work
  call rename
  jp z,held

.old:
  call flags
  bit 1,(hl)
  jr z,.prev
  ld hl,Backup
  ld de,Final
  call rename
  jp z,held

.prev:
  ld hl,(Cursor)
  ld de,Queue
  or a
  sbc hl,de
  jp z,failed
  ld hl,(Cursor)
  ld de,12
  or a
  sbc hl,de
  ld (Cursor),hl
  jr undo

locked:
  ld de,LockMsg
  jp report

held:
  ld de,HoldMsg
  jp report

LockMsg:  DB    "Read-only output$"
HoldMsg:  DB    "Check LIVE backups$"
DiskMsg:  DB    "LIVE write failed$"
Work:     DB    "LVN"
Backup:   DB    "LVO"
Final:    DB    0
Cursor:   DW    Queue
Queue:    DS    5*12+1
