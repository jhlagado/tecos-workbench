; CMDR's viewer and quick editor,
; included by cmdr.asm. It ends the key
; table. F3 views the current file's
; text. New files use the editor until
; the panel returns.
;
; Entry: A mode, HL text, BC length,
; DE capacity; text ends at (0006h).
; The text is the file's up to its
; first 1Ah: printable bytes and tabs
; in lines that all end in CR LF or
; all in LF. OMMORE and OMWROTE resume
; with the text, length and capacity
; after a failed or successful save.
; Return: A status, BC the length,
; SP as it came. OSEDIT saves and
; leaves, OSKEEP saves and resumes.
; OSSAME and OSCANC return the length
; given. IX may change.
;
; The text is a gap buffer from Buf to
; Lim. The cursor is the gap, from Gap
; to Tail. Every line ends in Eol
; bytes, CR LF or LF, and the cursor
; never sits between a CR and its LF.
; EdLeft is a multiple of 8, so tabs
; stop at the same cells on every row.

OMVIEW    EQU   0
OMEDIT    EQU   1
OMMORE    EQU   2
OMWROTE   EQU   3
OSSAME    EQU   0
OSCANC    EQU   1
OSEDIT    EQU   2
OSKEEP    EQU   3

DELCH     EQU   $7F

; A mode, HL text, BC length, DE
; capacity. A private stack, the LCD's
; cursor on, then the gap after the
; text and the cursor at its start.

; Bytes zeroed, as far as RepStr's
; length.

EDZERO    EQU   28

edEntry:
  ld (Sp0),sp    ; CMDR's, for back
  ld sp,Stack
  push af
  call curShow    ; keeps BC
  pop af
  ld (Len0),bc   ; for Same or Cancel
  cp OMMORE
  jr nc,again    ; resume after save
  ld (EdMode),a
  ld (Buf),hl
  ld (Top),hl    ; the first row
  push hl
  add hl,de
  ld (Lim),hl    ; the capacity's end
  ld (Tail),hl
  pop hl
  add hl,bc
  ld (Gap),hl    ; the gap at the end
  ld hl,Dirty    ; to RepStr's length
  ld b,EDZERO
  call zero
  ld hl,Mode     ; checked on input
  ld a,1
  bit 5,(hl)     ; bare LF
  jr nz,.eol
  inc a          ; otherwise CR LF

.eol:
  ld (Eol),a
  rst isTerm
  ld hl,HelpV
  jr z,.hint     ; LCD keys, once
  ld hl,0        ; terminal footer

.hint:
  ld (Msg),hl
  ld hl,(Buf)
  call goto      ; the text after it
  jr loop

; Resume from the returned text, HL
; and BC, with the cursor and top row
; restored. Only success clears Dirty.

again:
  push af
  add hl,bc
  ld (Gap),hl    ; the gap at the end
  ld hl,(Lim)
  ld (Tail),hl
  call toCur
  ld hl,NotMsg
  pop af
  cp OMWROTE
  jr nz,.msg
  xor a
  ld (Dirty),a
  ld hl,SaveMsg

.msg:
  ld (Msg),hl

; Show, take a key, act. A message
; shows until the next key, which still
; acts.

loop:
  xor a          ; full redraw on entry

.paint:
  call fix       ; Top, EdLeft, row
  call paint
  call key       ; A: the key
  cp KQUIT       ; F10 belongs to panels
  jr z,loop
  cp KHELP
  jr nz,.act
; Hide the text cursor while reading
; help and turn it on for the redraw.
; The viewer gets the read-only keys.
; Help uses the whole display.

  call curHide
  ld b,HVIEW
  ld a,(EdMode)
  or a
  jr z,.view
  ld b,0         ; its rows first

.view:
  ld a,b
  call help
  call curShow
  jr loop        ; keep the text view

.act:
  ld hl,0
  ld (Msg),hl    ; no message
  push af
  call do
  pop bc         ; B: original key

; A plain arrow changes just the cursor.
; A printable key changes one line.
; A selection, a shared message row
; or a new viewport needs every row.

  rst isTerm
  jr z,loop
  ld a,(SelWas)
  or a
  jr nz,loop
  ld a,b
  sub SPACE
  cp KLEFT+1-SPACE
  jr nc,loop
  sub DELCH-SPACE ; DEL zero, text < 0
  jr .paint

; Run key A's handler from EdKeys with
; A the key. Others are characters to
; insert, from space to 7Eh.

do:
  ld b,a         ; B: the key
  ld hl,SelOn
  ld a,(hl)
  ld (hl),0      ; dropped unless the
  inc hl         ; key keeps it
  ld (hl),a      ; SelWas
  ld a,b
  sub KSUP
  cp 8           ; Shift with any move
  jr nc,.plain
  push af
  call selKeep
  pop af
  add a,KUP
  ld b,a

.plain:
  ld hl,EdKeys
  jp keyB        ; returns to loop

; A key not in the table.

edChar:
  cp SPACE
  ret c          ; another control
  cp DELCH
  ret nc         ; or an unknown key

; Insert character A.

insert:
  ld b,a
  ld a,(SelWas)
  or a
  ld a,b
  jp nz,typeOver ; over the lines
  push af
  ld c,1         ; one byte of room
  call edRoom
  pop bc         ; B: the character
  ret c          ; refused
  ld a,b

put:
  ld hl,(Gap)
  ld (hl),a      ; before the cursor
  inc hl
  ld (Gap),hl

changed:
  ld a,1
  ld (Dirty),a   ; now ask to discard
  ret

; Enter splits the line with the text's
; own line end.

split:
  ld a,(Eol)
  ld c,a         ; room for the end
  call edRoom
  ret c
  ld a,(Eol)
  dec a          ; NZ: CR LF
  ld a,CR
  call nz,put
  ld a,LF
  jr put

; Backspace joins at a line's start.

rubout:
  ld a,(SelWas)
  or a
  jp nz,delSpan  ; the selected lines
  call mayCut
  ret c          ; viewing
  call before    ; HL: where it starts
  ret z          ; at the start
  ld (Gap),hl    ; into the gap
  jr changed

; NC when edits may add C bytes, or
; none for mayCut. CY: refused with a
; message.

mayCut:
  ld c,0

edRoom:
  ld a,(EdMode)
  or a
  ld hl,ViewMsg
  jr z,msgNo     ; viewing
  ld hl,(Tail)
  call subGap    ; the gap's size
  ld b,0
  sbc hl,bc      ; less what is needed
  ret nc
  ld hl,FullMsg

; Message HL. CY.

msgNo:
  ld (Msg),hl
  scf
  ret

; Ctrl-S saves and resumes at the
; same cursor, with its selection.

save:
  call mayCut
  ret c          ; viewing
  call findBack  ; the selection
  ld a,(Dirty)
  or a
  ld a,OSKEEP
  jr nz,edDone
  ld hl,SameMsg
  jp setMsg

; The save prompt and the writer
; refer to the same directory name.

editName:
  ld hl,NewRec
  ld a,(NewOn)
  or a
  ret nz
  jp curEnt

; Escape clears an active selection
; first. A second Escape can leave.

quit:
  ld a,(SelWas)
  or a
  ret nz         ; the selection only

; Unchanged text returns immediately.
; Enter saves, N discards
; and Escape resumes editing.

  ld a,(Dirty)
  or a
  jr z,edDone    ; OSSAME
  call curHide
  ld hl,NewRec
  call clrScr
  call nameAt
  ld hl,BackKey
  ld de,Scr+40
  call text
  ld hl,EdAsk
  call footer
  call freshKey

.key:
  call getKey    ; hide its cursor
  cp ESC
  jr nz,.answer
  call curShow
  jp findBack    ; restore selection

.answer:
  call upper     ; keep punctuation
  ld b,OSEDIT
  cp CR
  jr z,.out
  dec b          ; OSCANC
  cp 'N'
  jr nz,.key     ; require an answer

.out:
  ld a,b

; Close the gap and return status A:
; the length for a save request, else
; the length given.

edDone:
  push af
  call edPack
  call subBuf
  ld b,h
  ld c,l         ; BC: the length
  pop af
  cp OSEDIT
  jr nc,back
  ld bc,(Len0)
  jr back

; Close the gap, saving the cursor
; offset in Cur. HL is the text end.

edPack:
  ld hl,(Gap)
  call subBuf
  ld (Cur),hl    ; for again
  ld hl,(Lim)
  call goto      ; the gap after all
  ld hl,(Gap)
  ret

; Status A and length BC to CMDR with the
; cursor off and CMDR's stack.

back:
  push af
  call curHide
  pop af
  ld sp,(Sp0)
  ret
