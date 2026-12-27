; SHELL.COM's scripts: STARTUP.CMD and
; NAME.CMD, read a line at a time. The
; open file and the place in it are kept
; over programs in SH_SFCB, SH_SOFF and
; SH_SOPEN. Included by shell.asm.

; Cold boot: SYSTEM's STARTUP.CMD, its
; lines of startup origin. None is no
; error.

startup:
  ld a,(SH_SYS)
  ld (StName),a
  ld hl,StName
  ld a,$FF
  call open
  jp nextCmd

StName:   DB    0,"STARTUP CMD"
ScrExt:   DB    "CMD"

; Z: the piece's first word is a
; complete NAME.CMD, in FCBONE.

isScript:
  ld hl,(PIECE)
  ld de,FCBONE
  call PARSEFCB
  jr c,.no
  call UNAMBIG
  jr c,.no
  ld hl,FCBONE+9
  ld de,ScrExt
  ld b,3

.type:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz .type
  ret

.no:
  or 1           ; NZ: the ROM refuses
  ret

; No COM, SVC or MN3 of the name: try
; NAME.CMD. The ROM has started a row.

runScr:
  ld hl,(PIECE)
  ld de,FCBONE
  call PARSEFCB
  ld hl,ScrExt
  ld de,FCBONE+9
  ld bc,3
  ldir
  jr openRow

openScr:
  call CRLF      ; after the line

; Open FCBONE as the script, its lines
; as typed. Refused while a script is
; open or with no file. With no drive
; named it is the current one, named, so
; that a drive change in the script
; leaves the rest of it readable.

openRow:
  ld a,(SH_SOPEN)
  or a
  jp nz,BADW     ; scripts don't nest
  ld hl,FCBONE
  ld a,(hl)
  or a
  jr nz,.drive
  ld a,(CURDSK)
  inc a
  ld (hl),a

.drive:
  ld a,1
  call open
  jp c,BADW
  ld de,0        ; the search set FF00h
  call setCode
  jp sameRow

; Open the twelve bytes at HL, drive,
; name and type, as the script, A its
; SH_SOPEN. Carry: no file.

open:
  push af
  ld de,SH_SFCB
  ld bc,12
  ldir
  xor a
  ld b,SH_SOPEN-SH_SFCB-11

.zero:
  ld (de),a      ; the rest, SH_SOFF
  inc de         ; and SH_SOPEN
  djnz .zero
  ld de,SH_SFCB
  ld c,15
  call BDOS
  pop bc
  inc a          ; FFh: no file
  scf
  ret z
  ld a,b
  ld (SH_SOPEN),a
  or a
  ret

; The script's next line into SH_LINE,
; zero-ended: at most 127 characters,
; the rest of a longer one read past.
; CR, LF and CR LF each end a line.
; Empty lines and lines that start with
; ; are passed over. SH_ORG is set for
; its commands. Carry: no script, or its
; end, which closes it.

scrLine:
  ld a,(SH_SOPEN)
  or a
  scf
  ret z
  inc a          ; FFh to 0: startup
  sub 1          ; carry: startup
  sbc a,a        ; FFh or 0
  ld (SH_ORG),a

.line:
  xor a
  ld (SLoad),a   ; read the record again
  ld de,SH_LINE
  ld b,127       ; room left

.byte:
  call scrByte
  jr c,.eof
  cp CR
  jr z,.eol
  cp LF
  jr z,.eol
  inc b          ; full? A kept
  dec b
  jr z,.byte
  ld (de),a
  inc de
  dec b
  jr .byte

.eol:
  ld a,b
  cp 127
  jr z,.byte     ; nothing on it yet

.done:
  xor a
  ld (de),a
  ld a,(SH_LINE)
  xor ';'        ; NC
  ret nz
  ld a,(SH_SOPEN)
  or a
  jr nz,.line    ; a comment
  scf
  ret

; The end closes the script. A last line
; with no line end still runs.

.eof:
  xor a
  ld (SH_SOPEN),a
  ld a,b
  cp 127
  jr nz,.done
  scf
  ret

; The script's next byte in A, NC. Carry
; at a zero, at 1Ah or after the last
; record. SH_SOPEN is zero during a
; read, so a disk error ends the script.
; Keeps BC and DE.

scrByte:
  ld hl,SH_SOFF
  bit 7,(hl)
  jr z,.record
  ld (hl),0      ; the next record
  ld hl,(SH_SFCB+33)
  inc hl
  ld (SH_SFCB+33),hl
  xor a
  ld (SLoad),a

.record:
  ld a,(SLoad)
  or a
  jr nz,.take
  push bc
  push de
  ld hl,SH_SOPEN
  ld a,(hl)
  ld (hl),0
  push af
  call SETDMA
  ld de,SH_SFCB
  ld c,33
  call BDOS
  ld b,a
  pop af
  ld (SH_SOPEN),a
  ld a,b
  pop de
  pop bc
  or a
  scf
  ret nz         ; past the last record
  inc a
  ld (SLoad),a

.take:
  ld hl,SH_SOFF
  ld a,(hl)
  inc (hl)
  add a,LOW(DEFDMA)
  ld l,a
  ld h,0
  ld a,(hl)
  or a
  scf
  ret z
  cp $1A
  scf
  ret z
  or a
  ret
