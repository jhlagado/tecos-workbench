; TAS stmt routines from roomQ.

; roomQ maintains a ROOM-page margin
; between the image and heap, at least
; 257 bytes: enough for the longest
; string, 255 bytes, and for any
; instruction. It runs at each line and
; before each item of DB and DW, whose
; lines can emit far more than that. A
; slide repeats if it frees too little.
; slide reports an error when no records
; can move. Keeps HL. Changes A, BC
; and DE.

roomQ:
  ld a,(PTR+1)   ; Whole pages are
                 ; enough for this test.
  add a,ROOM     ; The image's page,
                 ; plus the margin.
  ld d,a
  ld a,(HEAPLO+1)
  cp d           ; No carry: the heap is
                 ; above the margin.
  ret nc
  call slide     ; Full: old records go
                 ; to the work file.
  jr roomQ       ; Test again, with what
                 ; that gained.

; endQ requires the end of a statement:
; past any blanks, only a comment or the
; line's end. Leaves HL there, A that
; byte; anything else is an error.

endQ:
  call eolSk     ; Z: nothing else is on
                 ; the line.
  ret z
  jp erText      ; Text that does not
                 ; belong.

; eolSk passes blanks, then tests the
; byte there as eolQ does.

eolSk:
  call skipB

; eolQ tests the byte in A: Z if it ends
; the code on a line, that is a comment,
; a line ending or the text's end.
; Changes only the flags.

eolQ:
  cp ';'         ; A comment ends the
                 ; code.
  ret z
  cp LF          ; The usual line end.
  ret z
  cp CR          ; The first byte of CR
                 ; LF.
  ret z
  cp EOFCH       ; The text's end.
  ret

; eolNext moves HL from a line's end to
; the start of the next line, skipping a
; comment. It leaves HL on EOFCH at a
; file's end. A bare CR is an error.
; Changes A, BC, DE
; and HL.

eolNext:
  ld a,(hl)
  cp EOFCH       ; The file's end stays
                 ; where it is.
  ret z
  cp ';'         ; A comment runs to its
                 ; line feed.
  jr z,skipLn
  inc hl         ; Past a line feed, or
                 ; a return.
  cp LF
  ret z          ; A line feed is the
                 ; whole ending.
  ld a,(hl)      ; A return must have a
                 ; line feed after it.
  cp LF
  jp nz,erBeg    ; A bare CR is an
                 ; error.
  inc hl         ; Past that line feed.
  ret

; skipLn passes the rest of a line,
; however long, with HL anywhere in it.
; The window always ends in a line feed,
; so CPIR needs no count. Stopping on
; that sentinel with more file to read
; refills the window and carries on.

skipLn:
  ld a,LF        ; CPIR looks for the
                 ; line feed.
  ld bc,0        ; BC of 0 lets CPIR run
                 ; up to 64K.
  cpir           ; The window's sentinel
                 ; always stops it.
  ld a,h         ; HL is one past the
                 ; byte found.
  cp WNLIMH      ; The sentinel is on
                 ; the window's last
                 ; page.
  ret c          ; Below it, a line
                 ; feed, or EOFF is set.
  push hl
  dec hl         ; HL at the byte CPIR
                 ; found.
  ld de,(WEND)   ; The sentinel's
                 ; address.
  or a
  sbc hl,de      ; Z if that byte is the
                 ; sentinel.
  pop hl
  ret nz         ; A real line feed,
                 ; before the sentinel.
  ld a,(EOFF)    ; Was this the file's
                 ; last window?
  or a
  ret nz         ; Yes: the line ends at
                 ; the sentinel.
  ex de,hl       ; HL is the sentinel:
                 ; reading goes on from
                 ; it.
  call refill    ; The window is read
                 ; afresh from there.
  jr skipLn      ; The comment goes on.

; mnLook looks up NAMBUF among the
; instructions and directives. Entries
; for one first letter sit together in
; MnTab and MnIdx gives where they
; start. Returns Z with DE at the
; entry's count byte, or NZ. Keeps HL.

mnLook:
  ld a,(NAMLEN)
  sub 2          ; Every operation has
  cp 5           ; two to six letters.
  jr nc,.none
  ld a,(NAMBUF)  ; Every operation
                 ; starts with a letter.
  sub 'A'        ; 'A' to 'Z' become 0
                 ; to 25.
  cp 26
  jr nc,.none    ; Not a letter: no
                 ; operation.
  push hl        ; The source waits.
  ld hl,MnIdx
  ld de,MnTab
  cp 'L'-'A'     ; L starts a second
  jr c,.first    ; set of offsets.
  ld de,MNLL

.first:
  call tabB
  ex de,hl

.entry:
  ld a,(de)      ; Entries hold the name
                 ; past its first
                 ; letter.
  or a           ; A zero ends the
  jr z,.miss     ; letter's entries.
  ld hl,NAMBUF+1
  ld a,(NAMLEN)
  dec a          ; Less the first
                 ; letter.
  ld b,a         ; B counts the name's
                 ; characters.

  call tabMatch
  jr nz,.skip
  pop hl
  ret

.skip:
  ld a,(de)
  inc de
  cp $13         ; Only counts have
  jr nc,.entry   ; inline forms.
  ld c,a         ; Three bytes for each
                 ; form.
  add a,a
  add a,c        ; A is three times the
                 ; count.
  add a,e        ; That many bytes past
                 ; DE.
  ld e,a
  jr nc,.entry   ; No carry into D.
  inc d
  jr .entry      ; On to the next entry.

.miss:
  pop hl         ; The source again.

.none:
  or 1           ; NZ: not an operation.
  ret

; isEqu tests whether HL is at the word
; EQU. Z with HL past it if so;
; otherwise NZ with HL unchanged.
; Changes A, BC and DE.

isEqu:

; D is the class table's page.

  ld d,HIGH(CLS)
  ld bc,TXTEQU   ; The word, zero-ended.
  push hl        ; The start, in case
                 ; this is not the word.

.cmp:
  ld e,(hl)
  ld a,(de)      ; The source byte,
                 ; folded by the table.
  ld e,a
  ld a,(bc)      ; The word's next byte.
  or a           ; A zero ends the word.
  jr z,.end
  cp e
  jr nz,.no      ; Not the word.
  inc hl
  inc bc
  jr .cmp

.end:
  or e           ; A is 0: this tests
                 ; the next byte's
                 ; class.
  jr nz,.no      ; A name character: a
                 ; longer word.
  pop de         ; Drop the saved start.
  ret            ; Z: the word was
                 ; found.

.no:
  pop hl         ; HL back at the start.
  or 1           ; NZ: not the word.
  ret
TXTEQU:   DB    "EQU",0

; nameQ requires HL to be at a name's
; first character: letter or underscore.
; Any other byte is an error, since
; nothing else starts a statement here.
; Returns with A the character's class.
; Changes DE.

nameQ:
  ld d,HIGH(CLS)
  ld e,(hl)
  ld a,(de)      ; The first byte's
                 ; class.
  cp 'A'
  ret nc         ; A letter or
                 ; underscore.
  jp erBeg       ; Anything else is an
                 ; error.

; percent handles a directive at a
; line's start, HL at the %. %INCLUDE is
; done here; any other word goes to
; pctOth with HL after it.

percent:
  inc hl         ; Past the %.
  call nameQ     ; A word must follow.
  call wordNo    ; The word's number.
  cp 4           ; Number 4 is %INCLUDE.
  jp nz,pctOth
  call skipB     ; The file's name comes
                 ; next.
  cp '"'         ; In double quotes.
  jp nz,erIncl   ; The quote is
                 ; required.
  inc hl
  ld (PATHS),hl  ; Past the quote.
  call incName   ; FCB and start of
  call tsPath    ; the basename in BC.
  call eolSk     ; Only a comment may
                 ; follow the name.
  jp nz,erIncl   ; Text after the name.
  call eolNext   ; The parent resumes at
                 ; its next line.
  call pushFile
  call tsIncQ    ; Starts the file, or
                 ; skips one already
                 ; seen.
  jp newLine     ; HL is the line to go
                 ; on from.
