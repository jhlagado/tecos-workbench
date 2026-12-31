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
  ld a,$81       ; startup, open
  call open
  jp nextCmd

Nested:   DB    "Script already open$"
StName:   DB    0,"STARTUP "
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
  call scrOpen
  jr z,.new
  call DOSSEQ    ; does NAME.CMD exist?
  DB 15*2        ; open FCBONE
  inc a
  jp z,BADW      ; no such command
  ld de,Nested
  jp ERRMSG      ; scripts do not nest

.new:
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
  call code0     ; the search set FF00h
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
  call scrOpen
  scf
  ret z
  rlca           ; bit 7: startup
  sbc a,a
  ld (SH_ORG),a

.line:
  ld hl,SH_SOPEN
  bit 2,(hl)     ; last line ran?
  jr nz,.close
  xor a
  ld (SLoad),a   ; reacquire the DMA
  ld de,SH_LINE
  ld b,127

.byte:
  call scrByte
  jr c,.eof
  ld hl,SH_SOPEN
  bit 1,(hl)     ; previous CR?
  res 1,(hl)
  jr z,.test
  cp LF          ; swallow paired LF
  jr z,.byte

.test:
  cp LF
  jr z,.done
  cp CR
  jr nz,.save
  set 1,(hl)     ; expect optional LF
  jr .done

.save:
  inc b          ; full? A kept
  dec b
  jr z,.byte
  ld (de),a
  inc de
  dec b
  jr .byte

.eof:
  ld a,b
  cp 127
  jr z,.close
  ld hl,SH_SOPEN
  set 2,(hl)     ; keep last line live

.done:
  xor a
  ld (de),a
  ld hl,LineLo
  inc (hl)       ; count physical lines
  jr nz,.check
  ld hl,LineHi
  inc (hl)

.check:
  ld a,(SH_LINE)
  cp ';'
  jr z,.line
  call skipLead
  jr z,.line
  ld hl,SH_SOPEN
  set 3,(hl)     ; test next result
  or a
  ret

.close:
  xor a
  ld (SH_SOPEN),a
  scf
  ret

; Between reads, reuse CR (set by
; random read) and R2 (always zero on
; entry) for the physical line number.

LineLo    EQU   SH_SFCB+32
LineHi    EQU   SH_SFCB+35

; NZ for FF00h to FFFEh. Both scripts
; and typed & use the same test.

didFail:
  ld de,$FFFF
  call setCode   ; read BDOS 108
  inc h
  jr nz,.ok
  inc l          ; FFFFh also succeeds
  ret

.ok:
  xor a
  ret

; Stop before either separator, even
; when the program returned through
; warm boot. Keep its result intact.

scrCheck:
  ld hl,SH_SOPEN
  bit 3,(hl)
  ret z
  call didFail
  ret z
  xor a
  ld (SH_SOPEN),a
  ld (SH_NEXT+1),a
  ld de,LineMsg
  call PUTS
  ld a,(LineHi)
  ld h,a
  ld a,(LineLo)
  ld l,a
  ld de,FailMsg
  call putCount
  jp CRLF

LineMsg:  DB    "Line $"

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
  ld a,(LineLo)
  push af
  ld a,(LineHi)
  push af
  xor a
  ld (LineHi),a  ; R2 for BDOS 33
  ld de,SH_SFCB
  ld c,33
  call BDOS
  ld b,a
  pop af
  ld (LineHi),a
  pop af
  ld (LineLo),a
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

; NZ while a command script is open.

scrOpen:
  ld a,(SH_SOPEN)
  or a
  ret
