; One CP/M file over XMODEM.
%INCLUDE "../../src/abi.inc"
          ORG   $0100
BDOS      EQU   5

start:
  ld hl,(6)      ; current TPA ceiling
  ld de,Top
  or a
  sbc hl,de
  jp c,failed
  ld sp,Top
  ld hl,(ABITAB)
  ld de,$4E54    ; TN
  or a
  sbc hl,de
  jp nz,failed
  ld hl,(ABITAB+2)
  ld de,$0641    ; A, major 6
  sbc hl,de
  jp nz,failed
  ld a,(ABIMIN)
  cp 11          ; TN_ROW
  jp c,failed
  ld e,$FF
  ld c,45        ; silent errors
  call BDOS
  ld c,TN_INFO
  call TEC_SVC
  ld a,b
  and HWBLCD+HWBGLCD+HWBVDC
  ld (Panel),a
  ld a,b
  and HWBMTX
  ld (Matrix),a
  call panelCls

  ld hl,$80
  ld e,(hl)
  ld d,0
  inc hl
  push hl
  add hl,de
  ld (hl),0
  pop hl
  call spaces
  ld de,Recv
  cp 'R'
  jr z,.verb
  ld de,SendCmd
.verb:
  ld a,(de)
  cp (hl)
  jp nz,usage
  inc hl
  inc de
  cp ' '
  jr nz,.verb
  call spaces
  push hl
  ld de,Target
  ld c,TN_PARSE
  call TEC_SVC
  jp c,usage
  ld a,(hl)
  cp ' '
  jr nz,.tail
  ld (hl),0      ; end display name
  inc hl
.tail:
  call spaces
  or a
  jp nz,usage
  ld hl,Target+1
  ld a,(hl)
  cp ' '
  jp z,usage
  ld bc,11
  ld a,'?'
  cpir
  jp z,usage

  pop hl
  ld b,0
  call row
  ld de,Data
  ld c,26
  call BDOS
  ld a,SOH
  ld (Header),a
  ld hl,$81
  call spaces
  ld de,Target
  cp 'R'
  jr z,.recv
  ld c,15        ; open for reading
  call lookup
  ld hl,Missing
  jp z,error
  ld hl,Sending
  call ready
  di
  jp send

.recv:
  ld a,'?'       ; any extent
  ld (Target+12),a
  call find
  ld hl,Exists
  jp nz,error
  ld a,(Target)
  ld (Temp),a
.pick:
  ; Skip the requested name even if
  ; it looks like a temporary file.
  ld hl,Target+1
  ld de,Temp+1
  ld b,11
.match:
  ld a,(de)
  cp (hl)
  jr nz,.test
  inc hl
  inc de
  djnz .match
  jr .another
.test:
  ld de,Temp
  call find
  jr z,.make
.another:
  ld hl,Temp+5
  inc (hl)
  ld a,(hl)
  cp '9'+1
  jr c,.pick
  ld hl,NoTemp
  jp error
.make:
  ld hl,Temp+12  ; clear EX to R2
  ld (hl),0
  ld de,Temp+13
  ld bc,23
  ldir
  ld de,Temp
  ld c,22
  call lookup
  jr nz,.go
  ld hl,DirFull
  jp error
.go:
  ld a,1
  ld (Pending),a
  ld hl,Getting
  call ready
  di
  jp receive

spaces:
  ld a,(hl)
  cp ' '
  ret nz
  inc hl
  jr spaces

; Z for absent. H distinguishes an
; ordinary miss from a drive error.
find:
  ld c,17        ; leave FCB intact
lookup:
  call BDOS
  inc a
  ret nz
  ld a,h
  or a
  ret z
diskErr:
  ld hl,DiskErrM
  jp error

fetch:
  ld de,Target
  ld c,20
  call BDOS
  or a
  ret z
  dec a
  scf
  ret z
  jr ioFail

save:
  ld de,Temp
  ld c,21
  call BDOS
  or a
  ret z
  ld hl,DirFull
  dec a
  jr z,stop
  ld hl,Full
  dec a
  jr z,stop
ioFail:
  ld hl,DiskErrM
  jr stop

; Leave interrupted work under Temp.
; Close once, before reusing the map
; as the second half of a rename FCB.
close:
  xor a
  ld (Pending),a
  ld de,Temp
  ld c,16
  jp BDOS

finish:
  call close
  inc a
  jr z,ioFail
  call keys
  ld hl,Target
  ld de,Temp+16
  ld bc,12
  ldir
  ld de,Temp
  ld c,23
  call BDOS
  inc a
  jr z,ioFail
  ld c,48
  call BDOS
  or a
  jr nz,ioFail
  call lastAck
success:
  ld hl,Done
  call result
  ld de,0
  jr exit

usage:
  ld b,0
  ld hl,UseRecv
  call row
  ld hl,UseSend
  jr error
abort:
  ld hl,Stopped
stop:
  push hl
  ld c,CAN
  call PUNCH
  ld c,CAN
  call PUNCH
  pop hl
  jr error
cancel:
  ld hl,Stopped
error:
  push hl
  ld a,(Pending)
  or a
  call nz,close
  pop hl
  call result
failed:
  ld de,$FF00
exit:
  ld c,108
  call BDOS
  jp 0

; Count in decimal on the panel.
tick:
  ld hl,Seq
  inc (hl)
  ld a,1
  ld (Started),a
  ld hl,Count+13
.next:
  inc (hl)
  ld a,(hl)
  cp '9'+1
  jr c,.show
  ld (hl),'0'
  dec hl
  jr .next
.show:
  ld hl,Count
  jr status
ready:
  push hl
  ld hl,Hint
  jr note
result:
  push hl
  ld hl,Blank
note:
  ld b,2
  call row
  pop hl
status:
  ld b,1
; Pad a zero-ended message to one
; LCD row. Keep B as the row number.
row:
  ld de,Line
  ld c,20
.next:
  ld a,(hl)
  or a
  jr z,.pad
  inc hl
  jr .put
.pad:
  ld a,' '
.put:
  ld (de),a
  inc de
  dec c
  jr nz,.next
  ld hl,Line
  ld a,(Panel)
  or a
  jr z,.raw
  ld d,b
  ld e,0
  ld b,20
  ld c,TN_ROW
  jp TEC_SVC
.raw:
  ld c,TN_LCD
  jp TEC_SVC

%INCLUDE "panel.asm"
%INCLUDE "wire.asm"
%INCLUDE "receive.asm"
%INCLUDE "send.asm"

Const:
Recv:     DB    "RECEIVE "
SendCmd:  DB    "SEND "
UseRecv:  DB    "XFER RECEIVE file",0
UseSend:  DB    "XFER SEND file",0
Blank:    DB    0
Hint:     DB    "Esc or Ctrl-C stops",0
Getting:  DB    "Ready to receive",0
Sending:  DB    "Ready to send",0
Exists:   DB    "File already exists",0
Missing:  DB    "File not found",0
NoTemp:   DB    "No temp name free",0
DirFull:  DB    "Directory full",0
Full:     DB    "Disk full",0
DiskErrM: DB    "Disk error",0
Order:    DB    "Wrong block number",0
Timeout:  DB    "Too many retries",0
Stopped:  DB    "Cancelled",0
Done:     DB    "Transfer complete",0

State:
Count:    DB    "Records 000000",0
Seq:      DB    1
Started:  DB    0
Pending:  DB    0
Temp:     DB    0,"XFER0   $$$"
          DB    '?'
EndFile:
Line      EQU   Temp+36
Matrix    EQU   Line+20
Panel     EQU   Matrix+1
Target    EQU   Panel+1
Tries     EQU   Target+36
Mode      EQU   Tries+1
Header    EQU   Mode+1
Number    EQU   Header+1
Data      EQU   Number+2
Check     EQU   Data+128
Stack     EQU   Check+2
Top       EQU   Stack+128
