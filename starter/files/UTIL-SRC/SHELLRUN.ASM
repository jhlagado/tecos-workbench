; SHELL.COM's command lines: why the ROM
; loaded it, the next piece of a line,
; the script or the prompt, and running
; one piece. Included by shell.asm.

; Entered by the ROM. SH_EVENT says why.
; newLine and nextCmd clear it, so that
; it isn't taken again at the next load.

shellRun:
  ld a,(SH_EVENT)
  ld b,a
  bit SHE_BOOT,b
  jp nz,startup  ; STARTUP.CMD first
  bit SHE_DROP,b
  jr nz,nextCmd  ; the rest dropped
  bit SHE_LINE,b
  jr nz,newLine  ; from function 47
  ld hl,(SH_RUN)    ; the piece refused
  ld (PIECE),hl
  bit SHE_NONE,b
  jp nz,runScr   ; NAME.CMD, or none
  bit SHE_BAD,b
  jp nz,BADW
  bit SHE_MON3,b
  jr z,nextCmd
  ld de,Mon3Msg
  jp ERRMSG

Mon3Msg:  DB    "MON3?$"

; A program's own command line takes the
; place of the rest of this one, as
; typed.

newLine:
  xor a
  ld (SH_EVENT),a
  ld (SH_ORG),a
  ld (SH_NEXT+1),a
  call firstWd
  jr z,nextCmd
  jr nextPart

; What runs next: the line's next piece,
; the script's next line or a typed one.
; Each command's output starts a page.

nextCmd:
  ld sp,STKTOP
  ld hl,0
  ld (SH_PAGE),hl
  ld hl,SH_EVENT
  bit SHE_DROP,(hl)
  ld (hl),0
  jr z,.line
  xor a
  ld (SH_NEXT+1),a

.line:
  ld hl,(SH_NEXT)
  ld a,h
  or a
  jr z,nextLine
  ld a,(SH_STATE)
  bit SHB_COND,a
  jr z,nextPart
  ld de,$FFFF    ; read the last code
  call setCode
  inc h          ; FF00h to FFFEh fail
  jr nz,nextPart
  inc l
  jr z,nextPart  ; FFFFh is no failure
  ld hl,(SH_NEXT)
  call split     ; skip, keep the code
  jr nextCmd

nextPart:
  ld hl,(SH_NEXT)
  call split
  call PROMPT    ; echo it
  ld hl,(PIECE)
  call PUTZ
  jp runPart

nextLine:
  call scrLine
  jr c,askLine   ; no script line
  call firstWd
  jr z,nextCmd   ; nothing on it
  jr nextPart

; Prompt for a line, unless EXIT ran in
; the script that has just ended. This
; load worked, so the ROM's count of
; failed ones starts again. ^C at the
; prompt warm boots from the read.

askLine:
  xor a
  ld (SH_ORG),a
  ld (SH_COUNT),a
  ld hl,SH_STATE
  bit SHB_EXIT,(hl)
  jr nz,leave
  call PROMPT
  ld a,$FF
  ld (SH_HIST),a    ; with the history
  ld de,SH_BUF
  ld c,10
  call BDOS
  ld hl,SH_LEN
  ld e,(hl)
  ld d,0
  inc hl
  add hl,de
  ld (hl),d      ; zero-ended
  call firstWd
  jp z,BDONE     ; an empty line
  call split
  jp runPart

leave:
  res SHB_SEL,(hl)
  res SHB_EXIT,(hl)
  set SHB_FRSH,(hl)
  jp 0           ; the row is ready

; The first piece of the line at
; SH_LINE, past blanks and !, for split
; to take from SH_NEXT, with HL at it. Z
; if there is none. A line that starts
; with & is refused: it would test the
; last line's code.

firstWd:
  ld hl,SH_LINE-1

.skip:
  inc hl
  ld a,(hl)
  cp SPACE
  jr z,.skip
  cp TAB
  jr z,.skip
  cp '!'
  jr z,.skip
  or a
  jr z,.none
  ld (SH_NEXT),hl
  cp '&'
  ret nz
  ld (PIECE),hl
  xor a
  ld (SH_NEXT+1),a
  ld c,1
  call fold
  jp OVBAD

.none:
  ld (SH_NEXT+1),a
  ret

; End the piece at HL at !, or at &
; after a blank, and before the blanks
; there. PIECE and SH_RUN are its start.
; SH_NEXT is the next piece or zero, and
; SHB_COND is set if only & came before
; it. DE follows the last nonblank and C
; is the byte before (HL).

split:
  ld (PIECE),hl
  ld (SH_RUN),hl
  ld d,h
  ld e,l
  ld c,SPACE     ; after a blank

.scan:
  ld a,(hl)
  or a
  jr z,.last     ; the last piece
  cp '!'
  jr z,.sep      ; always splits
  cp '&'
  jr nz,.keep
  ld a,c
  cp SPACE
  jr z,.sep
  cp TAB
  jr z,.sep
  ld a,'&'       ; inside a word

.keep:
  ld c,a
  inc hl
  cp SPACE
  jr z,.scan
  cp TAB
  jr z,.scan
  ld d,h
  ld e,l         ; the text's end
  jr .scan

; A run of separators with a ! in it is
; unconditional.

.sep:
  ld b,1         ; 1: only & so far
  ld a,(hl)      ; DE may equal HL
  cp '!'
  jr nz,.cut
  dec b          ; always run

.cut:
  xor a
  ld (de),a

.run:
  inc hl
  ld a,(hl)
  cp SPACE
  jr z,.run
  cp TAB
  jr z,.run
  cp '&'
  jr z,.run
  cp '!'
  jr nz,.next
  ld b,0
  jr .run

.next:
  or a
  jr nz,.more

.last:
  ld h,a         ; nothing after it
  ld b,a

.more:
  ld (SH_NEXT),hl
  ld hl,SH_STATE
  res SHB_COND,(hl)
  dec b
  ret nz
  set SHB_COND,(hl)
  ret

; Run the piece at PIECE. Its first word
; is folded to upper case, and the rest
; too except after ECHO and PAUSE.

runPart:
  ld de,0
  call setCode   ; success so far
  xor a
  ld (SH_COUNT),a
  ld hl,(PIECE)
  ld c,SPACE+1
  call fold
  ld de,RAWTAB
  call lookUp
  ld hl,(PIECE)
  ld c,1
  call fold
  ld hl,(PIECE)
  ld a,(hl)
  sub 'A'        ; a drive letter?
  cp 16
  jr nc,.name
  ld e,a
  inc hl
  ld a,(hl)
  cp ':'
  jr nz,.name
  inc hl
  call SKIPSP
  or a
  jr nz,.name    ; more than D:

; Change the drive and end: the ROM logs
; it in at warm boot.

  ld c,14
  push de
  call BDOS
  pop de
  ld a,e
  ld (CURDSK),a
  jp 0

.name:
  ld de,SHTAB
  call lookUp
  call isScript
  jp z,openScr

; Not the shell's: the ROM runs it.

  ld a,1<<SHE_RUN
  ld (SH_EVENT),a
  jp 0

; Fold a to z from HL to the first byte
; below C, where HL ends.

fold:
  ld a,(hl)
  cp c
  ret c
  cp 'a'
  jr c,.next
  cp 'z'+1
  jr nc,.next
  and $DF
  ld (hl),a

.next:
  inc hl
  jr fold

; ECHO text: the text after its blanks,
; in its own case.

echo:
  call textRow
  call PUTZ
  jp BDONE

; PAUSE [text]: the text or [more], then
; a key, read with no echo. ^C ends the
; script and drops the rest of the line,
; with FF00h. In a program both are the
; caller's and stay.

pause:
  call textRow
  or a
  jr nz,.text
  ld hl,MoreMsg

.text:
  call PUTZ

.key:
  ld e,$FF
  ld c,6
  call BDOS
  or a
  jr z,.key
  cp 3
  jp nz,BDONE
  ld a,(Mode)
  or a
  jr nz,.fail
  ld (SH_SOPEN),a
  ld (SH_NEXT+1),a

.fail:
  jp FAILED

MoreMsg:  DB    "[more]",0

; A new row, then HL past blanks with A
; its byte.

textRow:
  call CRLF
  jp SKIPSP

; EXIT: leave the shell for the ROM's
; prompt, once any script has ended. The
; rest of the line is dropped. A program
; just ends.

exit:
  call SKIPSP
  or a
  jp nz,OVBAD    ; EXIT X
  ld a,(Mode)
  or a
  jp nz,0
  ld (SH_NEXT+1),a
  ld hl,SH_STATE
  set SHB_EXIT,(hl)
  jp BDONE
