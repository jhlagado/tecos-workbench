; SHELL.COM's command lines: why the ROM
; loaded it, the next piece of a line,
; the script or the prompt, and running
; one piece. Included by shell.asm.

; Entered by the ROM. SH_EVENT says why.
; newLine and nextCmd clear it, so that
; it isn't taken again at the next load.

shellRun:
  call loadEnd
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
  jr z,.monitor
  ld de,CantRun
  call PUTS
  ld hl,(PIECE)
  call putWord
  jp FAILED

.monitor:
  bit SHE_MON3,b
  jr z,nextCmd
  ld de,Mon3Msg
  jp ERRMSG

CantRun:  DB    "Cannot run",CR,LF,"$"
Mon3Msg:  DB    "MON3 unavailable$"

; A program's own command line takes the
; place of the rest of this one, as
; typed.

; Private bits 1 to 3 last for this BDOS
; 47 line, including warm boots: any
; such line, one of Commander's with no
; echo, and one to hold at [Press a key].

SHB_CHN   EQU   1
SHB_QT    EQU   2
SHB_HOLD  EQU   3

newLine:
  call carry     ; before these change
  ld hl,SH_STATE
  set SHB_CHN,(hl)
  res SHB_QT,(hl)
  res SHB_HOLD,(hl)
  xor a
  ld (SH_EVENT),a
  ld (SH_ORG),a
  ld (SH_NEXT+1),a
  call firstWd
  jr z,nextCmd
  call quiet
  jr nextPart

; What runs next: the line's next piece,
; the script's next line or a typed one.

nextCmd:
  ld sp,STKTOP
  ld hl,SH_EVENT
  bit SHE_DROP,(hl)
  ld (hl),0
  jr z,.line
  xor a
  ld (SH_NEXT+1),a
  call dirDrop

.line:
  call scrCheck
  ld hl,(SH_NEXT)
  ld a,h
  or a
  jr z,nextLine
  ld a,(SH_STATE)
  bit SHB_COND,a
  jr z,nextPart
  call didFail   ; check the & condition
  jr z,nextPart
  ld hl,(SH_NEXT)
  call split     ; skip, keep the code
  jr nextCmd

nextPart:
  ld hl,(SH_NEXT)
  call split
  call cmdBack
  ld hl,SH_STATE
  bit SHB_QT,(hl)
  jp nz,runPart
  ld a,(SH_ORG)  ; quiet startup
  or a
  jp nz,runPart
  call PROMPT    ; echo it
  ld hl,(PIECE)
  call PUTZ
  jp runPart

nextLine:
  ld hl,SH_STATE
  res SHB_CHN,(hl)
  res SHB_QT,(hl)
  call scrLine
  jr c,askLine   ; no script line
  call firstWd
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
  ld hl,SH_SOFF
  ld b,(hl)
  ld (hl),a      ; once only
  ld hl,SH_STATE
  bit SHB_EXIT,(hl)
  jr nz,leave
  inc b          ; RET_RAN?
  call z,dirAgain
  call PROMPT
  ld a,$FF
  call readBuf
runPick:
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

; A is SH_HIST: FFh or the cursor's
; place in a prepared line.

readBuf:
  ld (SH_HIST),a    ; with the history
  ld de,SH_BUF
  ld c,10
  jp BDOS

leave:
  res SHB_SEL,(hl)
  res SHB_EXIT,(hl)
  set SHB_FRSH,(hl)
  jp 0           ; the row is ready

; DIR's place over the programs it runs.
; No script is open, so SH_SOFF is free
; to say so: it counts to 80h in one.
; Opening a script clears it.

RetName   EQU   SH_SFCB
RetPat    EQU   SH_SFCB+11
RetDrv    EQU   SH_SFCB+23
RetRow    EQU   SH_SFCB+24
RET_DIR   EQU   $FD   ; DIR is back
RET_SET   EQU   $FE   ; DIR's line
RET_RAN   EQU   $FF   ; a program ran

; The line has ended. Return for the
; prompt after a failure. Let output be
; read, then list again. SH_SOFF was
; cleared first, so no error in here
; starts DIR a second time.

dirAgain:
  call didFail
  ret nz
  ld a,(SH_VIS)
  add a,a
  call nz,holdKey
  ld a,(RetDrv)  ; the prompt's drive
  ld (CURDSK),a
  ld e,a
  ld c,14
  call BDOS
  pop hl         ; keep the stack level
  ld a,RET_DIR
  ld (SH_SOFF),a
  ld hl,RetPat
  jp dirRedo

; Forget it, unless a script is open.
; A is what SH_SOFF was.

dirDrop:
  ld hl,SH_SOFF
  ld a,(hl)
  cp RET_DIR
  ret c
  ld (hl),0
  ret

; Past blanks and ! from SH_LINE, with
; HL at the first remaining byte and Z
; if none.

skipLead:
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
  ret

; The first piece of the line at
; SH_LINE, past blanks and !, for split
; to take from SH_NEXT, with HL at it. Z
; if there is none. A line that starts
; with & is refused: it would test the
; last line's code.

firstWd:
  call skipLead
  jr z,.none
  ld (SH_NEXT),hl
  cp '&'
  ret nz
  xor a
  ld (SH_NEXT+1),a
  call CRLF
  ld de,UseAmp
  jp ERRMSG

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
  call code0     ; success so far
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
  call checkDrv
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

  ld hl,SH_SOFF
  ld a,(hl)
  cp RET_SET
  jr nz,.start
  inc (hl)       ; RET_RAN

.start:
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

; PAUSE [text]: the text or [Press a key], then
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
  cp 27
  jp z,FAILED
  cp 3
  jp nz,BDONE
  ld a,(Mode)
  or a
  jr nz,.fail
  ld (SH_NEXT+1),a

.fail:
  jp FAILED

MoreMsg:  DB    "[Press a key]",0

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
  ld de,UseExit
  call noArgs
  ld a,(Mode)
  or a
  jp nz,0
  ld (SH_NEXT+1),a
  ld hl,SH_STATE
  set SHB_EXIT,(hl)
  jp BDONE

; Leave the fourth LCD row for the
; prompt. CD lists the drives.

welcome:
  ld de,UseStart
  call noArgs
  call putCls
  ld de,Title
  call PUTS
  call svcInfo   ; DE is ROM version
  push de
  ld l,d
  call decimal
  call putDot
  pop de
  ld l,e
  call decimal
  ld de,Hint
  call PUTS
  ld hl,(6)      ; current BDOS entry
  dec h          ; less page zero
  ld e,0
  call PUTNT
  ld de,Room
  call PUTS
  jp BDONE

decimal:
  ld h,0
  ld e,h
  jp PUTNT

noArgs:
  call args
  or a
  ret z
  jp OVBAD

UseExit:  DB    "EXIT$"
UseStart: DB    "WELCOME$"
UseAmp:   DB    "command &command$"
Title:    DB    "Tecos $"
Hint:     DB    CR,LF
          DB    "For help, type HELP."
          DB    CR,LF,"$"
Room:     DB    " bytes RAM free$"

; Before split cuts the line, see if it
; ends in Commander's marked return. If
; so clear the screen and echo nothing.
; A space shows whether this console
; counts cells in SH_VIS: serial and a
; ROM before starter 153 do not, so the
; line is held.

quiet:
  ld de,(SH_NEXT)
  call final
  call backMark
  ret nz
  call dirDrop   ; Commander's instead
  ld hl,SH_STATE
  set SHB_QT,(hl)
  xor a
  ld (SH_VIS),a
  call putSp     ; keeps HL
  ld a,(SH_VIS)
  or a
  jr nz,.clear
  set SHB_HOLD,(hl)

.clear:
  call code0     ; no old failure
  call putCls

; Commander's drive change comes first.
; Another alone needs no message.

  ld hl,(SH_NEXT)
  inc hl
  inc hl
  inc hl
  call SKIPSP
  call .drive
  cp '!'
  ret z
  ld de,TedCmd
  ld b,3
  call .match
  jr nz,.work
  cp '.'
  jr nz,.end
  ld b,4
  call .match
  jr nz,.work

.end:
  cp '!'
  jr z,.ted
  cp SPACE

.ted:
  ld hl,LoadTed
  jr z,.show

.work:
  ld hl,Working

.show:
  call loading
  ld a,$80       ; only the message
  ld (SH_VIS),a
  ret

; Past D: at HL if there. A is the byte
; at HL.

.drive:
  inc hl
  ld a,(hl)
  inc hl
  cp ':'
  jr z,.byte
  dec hl
  dec hl

.byte:
  ld a,(hl)
  ret

; Z: B bytes at HL match DE's in either
; case. A is the byte after them.

.match:
  ld a,(hl)
  or $20
  ld c,a
  ld a,(de)
  cp c
  ret nz
  inc hl
  inc de
  djnz .match
  ld a,(hl)
  cp a
  ret

TedCmd:   DB    "ted.com"

; Write one row without wrapping on
; the LCD. Leave the next line free
; for any loader diagnostic.

loading:
  ld de,0
  ld bc,20*256+TN_ROW
  jp TEC_SVC

LoadTed:  DB    "Loading TED...      "
Working:  DB    "Working...          "
LoadCmdr: DB    "Loading Commander..."

; Commander gives the LCD back as it
; found it. On its next handoff remove
; only the restored loading row. Use
; the idle command buffer for TN_LSAV.

loadEnd:
  ld hl,SH_STATE
  bit SHB_QT,(hl)
  ret z
  ld a,(SH_NEXT+1)
  or a
  ret nz         ; still on the line
  call svcInfo
  bit 3,b        ; LCD console
  ret z
  ld hl,LBUF
  ld bc,TN_LSAV
  call TEC_SVC
  ret c
  ld hl,LBUF
  ld bc,256+TN_LSAV
  call TEC_SVC
  ld hl,LBUF
  ld de,LoadCmdr
  ld b,20

.same:
  ld a,(de)
  cp (hl)
  ret nz
  inc hl
  inc de
  djnz .same
  ld de,LoadOff
  jp PUTS

LoadOff:  DB    27,"[H",27,"[K$"

; DE: a line. HL at its last piece and
; DE at its zero.

final:
  ld l,e
  ld h,d

.scan:
  ld a,(de)
  or a
  ret z
  inc de
  cp '!'
  jr nz,.scan
  jr final

; A program in a Commander line can give
; function 47 a line of its own, as TED
; and BASIC do to build. Put the pending
; return, and no other piece, after it.
; keep saved it in SH_SFCB. Nothing is
; pending once Commander has started or
; after ^C, and a typed line is not
; quiet. A line with its own return, or
; no room for this one, stays as it is.

carry:
  ld a,(SH_NEXT+1)
  or a
  ret z
  ld a,(SH_STATE)
  bit SHB_QT,a
  ret z
  ld a,(SH_SOPEN)
  or a
  ret nz         ; a script's FCB there
  ld de,SH_LINE
  call final
  push de
  call backMark
  pop bc         ; the line's end
  ret z
  ld de,SH_SFCB  ; SH_SOPEN ends it
  call final
  push bc
  push de
  push hl
  call backMark
  pop hl
  pop de
  pop bc
  ret nz
  ld a,e
  sub l
  add a,c
  ret c          ; past SH_LINE's page
  inc a
  ret z          ; no room for the zero
  ld e,c
  ld d,b
  ld a,'!'
  ld (de),a

.copy:
  inc de
  ld a,(hl)
  ld (de),a
  inc hl
  or a
  jr nz,.copy
  dec de
  ex de,hl
  res 1,(hl)     ; a carried return
  ret

; Save the return at the end of this
; line for carry, or a zero for none, if
; no script needs SH_SFCB. The search
; for NAME.CMD writes there, so do it at
; each piece. Bit 1 of A is clear for a
; carried return.

keep:
  ld de,(SH_NEXT)
  ld a,d
  or a
  jr nz,.find
  ld de,(PIECE)

.find:
  call final
  push hl
  call backMark
  pop hl
  ld a,2
  jr nz,.none
  inc de
  ld a,(de)
  jr .save

.none:
  ld hl,SH_SOPEN ; a zero, if used

.save:
  ld b,a
  ld a,(SH_SOPEN)
  or a
  ld a,b
  ret nz
  ld de,SH_SFCB
  ld bc,36
  ldir
  ret

; A final D:CMDR L:file R: or
; D:CMDR L: R:file followed by a space
; and 1Eh (edited, so follow the drive)
; or 1Fh, or 1Ch and 1Dh when carried. A
; line with cells to read waits for a
; key. So does one with a failed piece,
; unless carried: the program that gave
; the line reports its failures.
; split left DE just past the piece.
; All of SH_LINE is on the same page.

cmdBack:
  ld a,(SH_SOFF)
  cp RET_SET
  ret nc         ; DIR has SH_SFCB
  ld hl,SH_STATE
  bit SHB_CHN,(hl)
  ret z
  push de
  call keep
  and 2
  call nz,didFail  ; the piece before
  pop de
  jr z,.last
  ld hl,SH_STATE
  set SHB_HOLD,(hl)

.last:
  ld a,(SH_NEXT+1)
  or a
  ret nz
  ld hl,(PIECE)
  call backMark
  ret nz

.back:
  xor a
  ld (de),a      ; strip before echo
  ld a,(SH_SOPEN)
  and 9          ; open and line read
  cp 1           ; new script only
  jp z,nextCmd   ; SP reset, script next
  pop hl         ; bypass echo
  inc de
  ld a,(de)
  rrca
  jr c,.result
  ld a,(CURDSK)
  add a,'A'
  ld (bc),a      ; follow drive changes

.result:
  ld hl,SH_STATE
  bit SHB_HOLD,(hl)
  jr nz,.hold
  ld a,(SH_WID)
  or a
  jr z,.hold     ; changed to serial
  ld a,(SH_VIS)
  add a,a        ; not the message
  jr nz,.hold
  ld hl,LoadCmdr
  call loading
  jp runPart

.hold:
  call holdKey
  jp runPart

holdKey:
  call drain
  ld hl,MoreMsg
  call PUTZ

.wait:
  call poll
  or a
  jr z,.wait
  jp drain       ; rest of an arrow

; HL to DE is the return piece. On
; success Z, DE at the marker space
; and BC at the active drive.

backMark:
  ld a,e
  sub l
  cp 15          ; shortest: file is ?
  jr c,backBad
  cp 27          ; twelve characters
  jr nc,backBad
  dec de
  ld a,(de)
  and $FC
  cp $1C
  ret nz
  dec de
  ld a,(de)
  cp SPACE
  ret nz
  call backDrv
  ret nz
  ld bc,BackCmd

.name:
  ld a,(bc)
  inc bc
  cp (hl)
  ret nz
  inc hl
  cp SPACE
  jr nz,.name

; Exactly one panel has a name. Keep
; that drive's address in BC.

  ld b,h
  ld c,l
  call backDrv
  ret nz
  ld a,(hl)
  cp SPACE
  jr nz,.left
  inc hl
  ld c,l
  call backDrv
  ret nz
  call backFile
  ret nz
  jr .atEnd

.left:
  call backFile
  ret nz
  ld a,l
  cp e
  jr nc,backBad
  inc hl
  call backDrv
  ret nz

.atEnd:
  ld a,l
  cp e
  ret

backBad:
  or 1
  ret

backDrv:
  ld a,(hl)
  sub 'A'
  cp 16
  jr nc,backBad
  inc hl
  ld a,(hl)
  inc hl
  cp ':'
  ret

backFile:
  ld a,(hl)
  cp SPACE+1
  jr c,.bad

.next:
  inc hl
  ld a,(hl)
  cp SPACE
  ret z
  jr nc,.next

.bad:
  or 1
  ret

BackCmd:  DB    "CMDR "
