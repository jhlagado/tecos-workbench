; INPUT and GET. The compiled INPUT
; calls IN_START, then IN_ITEM for each
; target, storing each item as it
; comes, then IN_END. A line is read
; with BDOS function 10, which echoes
; the keys and the closing CR, and
; INPUT adds the LF.
;
; Items are separated by commas, and a
; quoted item may hold commas. Too few
; items ask for more with ??, and extra
; ones are EXTRA IGNORED. A bad number,
; text after a quoted item or a quoted
; item for a number prints REDO FROM
; START and the statement starts again.
; A blank line at the first prompt
; leaves the statement.
;
; The imports are the console's print
; and context, the transfer module's
; error raise, the string module's
; ST_MAKE and ST_BYTE, and F32DEC, the
; decimal parser that VAL uses.

; Start an INPUT: print the B bytes at
; HL, if any, and "? ", then read a
; line. The return address, the first
; item's code, is kept with the stack
; pointer for a restart. DE is the
; address past the statement, where a
; blank line leaves to. Main registers
; change.

IN_START:
  jp I_START

; Take the next INPUT item.

IN_ITEM:
  jp I_ITEM

; Finish INPUT and check trailing text.

IN_END:
  jp I_END

; Read a key without waiting.

IN_GET:
  jp I_GET

; The implementations below have the
; same public offsets in both variants.

I_START:
  xor a          ; no REDO pending
  ld (INRPEND),a
  ld (INPROMP),hl
  ld (INEXIT),de
  ld a,b         ; prompt length
  ld (INPLEN),a
  pop de         ; DE = the first item
  ld (INRET),de
  ld (INSP),sp   ; the caller's stack
  push de        ; back as it was
  call INASK
  jp INBLANK     ; leave if blank

; Print the prompt and "? ", and read a
; line. INREAD prints the B bytes at HL
; instead, then reads.

INASK:
  ld hl,(INPROMP)
  ld a,(INPLEN)  ; prompt length
  ld b,a
  or a           ; a prompt?
  call nz,RT_PRINT
  ld hl,INQ      ; "? "
  ld b,2

INREAD:
AT_MARK:
  call RT_PRINT  ; the prompt mark
  call lnRead

; The BDOS echoed the CR. The LF, sent
; through the console, also sets the
; column to 0.

  ld hl,INLF
  ld b,1
AT_LF:
  call RT_PRINT
  ld hl,INBUF+1  ; the count
  ld a,(hl)      ; bytes typed
  inc hl         ; the text
  ld (INPTR),hl
  ld (INLEFT),a  ; bytes unread
  xor a          ; no item taken yet
  ld (INTAKEN),a
  ret

; Read the next item into the slot at
; DE: an f32 when A is 0, a string when
; A is 2. The line used up asks for
; another with ??, and a blank line
; there is one empty item, 0 or "", as
; in the reference. A pending REDO is
; taken first. Main registers change.

I_ITEM:
  ld (INSLOT),de
  ld (INKIND),a  ; kind wanted
  call INRCHK    ; a REDO pending?
  ld a,(INTAKEN)
  or a           ; the line's first?
  jr z,INITEM    ; no comma before it
  call INSKIP    ; A = next byte
  jr z,INMORE    ; the line is used up
  cp ','         ; the separator?
  jr nz,INITEM
  call INADV     ; past it
  jr INITEM

INMORE:
  ld hl,INQQ     ; "?? "
  ld b,3
  call INREAD    ; a new line

INITEM:
  ld a,1         ; an item is taken
  ld (INTAKEN),a
  call INSKIP    ; past leading spaces
  ld hl,(INPTR)  ; the item's start
  ld (INTEXT),hl
  cp 34          ; quoted?
  jr z,INQUOTE
  ld b,0         ; its length

; Unquoted: up to a comma or the end.

INUNQ:
  ld a,(INLEFT)  ; bytes unread
  cp b           ; all taken?
  jr z,INUEND
  ld a,(hl)
  cp ','         ; the item's end?
  jr z,INUEND
  inc hl         ; part of it
  inc b
  jr INUNQ

INUEND:
  ld a,b         ; its length
  ld (INLEN),a
  call INTAKE    ; consume B bytes
  ld a,(INKIND)  ; kind wanted
  or a           ; a number wanted?
  jr nz,INSTR

; A number: the whole item must parse,
; trailing spaces aside.

%IF INNUMS
  ld hl,(INTEXT)
  ld a,(INLEN)   ; its length
  ld b,a
  ld de,(INSLOT)
  ld c,0         ; ASCII signs
  call F32DEC    ; into the slot

INNUMSP:
  ld a,b         ; bytes left
  or a           ; all parsed?
  ret z
  ld a,(hl)
  cp 32          ; a trailing space?
  jr nz,INRLATE
  inc hl         ; skip it
  dec b
  jr INNUMSP

%ELSE
  jp INSTR       ; string-only INPUT
%ENDIF

; Quoted: up to the closing quote, or
; the end if there is none.

INQUOTE:
  call INADV     ; past the quote
  ld hl,(INPTR)  ; the text
  ld (INTEXT),hl
  ld b,0         ; its length

INQLP:
  ld a,(INLEFT)  ; bytes unread
  cp b           ; all taken?
  jr z,INQEND
  ld a,(hl)
  cp 34          ; the closing quote?
  jr z,INQEND
  inc hl         ; part of it
  inc b
  jr INQLP

; Only spaces, then a comma or the end,
; may follow the closing quote.

INQEND:
  ld a,b         ; its length
  ld (INLEN),a
  call INTAKE    ; consume the text
  call INSKIP    ; A = next byte
  cp 34          ; the closing quote?
  call z,INADV
  call INSKIP    ; a comma or the end?
  jr z,INQOK
  cp ','
  jp nz,INREDO   ; no: start again

; A quoted item is never a number.

INQOK:
  ld a,(INKIND)  ; kind wanted
  or a           ; a number wanted?
  jr z,INREDO

; Make the string from the item's text.

INSTR:
  ld hl,(INTEXT)
  ld a,(INLEN)   ; its length
  ld b,a
  ld de,(INSLOT)
  jp ST_MAKE     ; into string space

; Text after a number: as in the
; reference, the number is stored, and
; the restart waits for the next item
; or the statement's end. A changes.

INRLATE:
  ld a,1         ; a REDO is pending
  ld (INRPEND),a
  ret

; Take a pending REDO, or return with
; only A changed.

INRCHK:
  ld a,(INRPEND)
  or a           ; pending?
  ret z
  xor a          ; taken now
  ld (INRPEND),a

; Restart the statement: say so, ask
; again, drop everything the items
; pushed and go back to the first item.
; Items already stored keep their new
; values.

INREDO:
  ld hl,INREDOM  ; REDO FROM START
  ld b,INREDON
AT_REDO:
  call RT_PRINT
  ld sp,(INSP)
  call INASK
  ld hl,(INRET)  ; the first item
  push hl

; Leave the statement by its exit when
; the line is blank, or return to the
; first item.

INBLANK:
  ld a,(INLEFT)
  or a           ; blank?
  ret nz         ; no: the items
  pop hl         ; not to the items
  ld hl,(INEXIT)
  jp (hl)        ; past the statement

; End an INPUT: take a pending REDO,
; and anything left on the line is
; EXTRA IGNORED. Main registers change.

I_END:
  call INRCHK    ; a REDO pending?
  call INSKIP    ; A = next byte
  ret z          ; nothing left
  ld hl,INXTRA   ; EXTRA IGNORED
  ld b,INXTRAN
AT_EXTRA:
  jp RT_PRINT

; Skip spaces. Return A, the next byte,
; and Z at the line's end. A zero byte
; in the line returns NZ and A = 0. B,
; DE and HL may change.

INSKIP:
  ld a,(INLEFT)  ; bytes unread
  or a           ; the line's end?
  ret z
  ld hl,(INPTR)
  ld a,(hl)      ; the next byte
  cp 32          ; a space?
  jr nz,INSKNZ
  call INADV     ; skip it
  jr INSKIP

INSKNZ:
  or a           ; NZ: not the end
  ret nz
  inc a          ; a zero byte is data,
  ld a,0         ; so NZ with A = 0
  ret

; Consume one byte, or B bytes from
; INTAKE. A, DE and HL change, and
; INADV sets B to 1.

INADV:
  ld b,1         ; one byte

INTAKE:
  ld hl,(INPTR)  ; the cursor
  ld e,b
  ld d,0         ; B as a word
  add hl,de
  ld (INPTR),hl  ; moved on
  ld a,(INLEFT)  ; bytes unread
  sub b
  ld (INLEFT),a  ; fewer now
  ret

; GET: the waiting key, if any, into
; the slot at DE. When A is 2 it is a
; one-byte string, or "" with no key.
; When A is 0 it is a digit's value, or
; 0 with no key, and any other key is
; SYNTAX. Main registers change.

I_GET:
  ld (INSLOT),de
  ld (INKIND),a  ; kind wanted
  ld e,$FF       ; a key, without wait
  ld c,6         ; direct console
  push ix        ; the BDOS may change
  push iy        ; them
AT_GET:
  call BkKey
  pop iy
  pop ix
  ld (INKEY),a   ; the key, or 0
  ld b,a
  ld a,(INKIND)  ; kind wanted
  or a           ; a number wanted?
  jr z,INGNUM
  ld a,b         ; the key
  or a           ; none: ""
  ld hl,INKEY    ; its byte
  ld de,(INSLOT)
AT_LEN:
  ld b,1
  jr nz,INGSTR
  ld b,0         ; or none

INGSTR:
  jp ST_MAKE     ; make the string

INGNUM:
  ld a,b         ; the key
  or a           ; none: 0
  jr z,INGVAL
  sub '0'        ; its digit value
  cp 10          ; a digit?
  jr nc,INGSYN

INGVAL:
  ld hl,(INSLOT)
  jp ST_BYTE     ; A as f32

INGSYN:
  ld hl,(RT_CTX)
  ld de,INSYN    ; SYNTAX
  ld b,INSYNN
  jp GORAIS      ; never returns

; Read a line for INPUT from the keys,
; in the INPUT module, by the rules of
; getLine in the interpreter: Backspace
; rubs out, other control keys and
; escape sequences do nothing, Ctrl-C
; stops the program at bkKey, and a
; line past 80 bytes is REDO FROM
; START. In a program that opens files,
; lnKey calls chLine. Only IX and IY
; survive.

lnRead:
  ld hl,INBUF+1  ; the count
  ld (hl),0
lnNext:
  call lnKey
  cp 27
  jr z,lnEsc
  cp 13
  jr z,lnEcho    ; the line is done
  cp 8
  jr z,lnRub
  cp 127
  jr z,lnNext
  cp 32
  jr c,lnNext
  ld c,a         ; the key
  ld a,(hl)
  cp 80          ; no room?
  jr z,lnFull
  inc (hl)
  ld e,(hl)
  ld d,0
  push hl
  add hl,de
  ld (hl),c
  pop hl
  ld a,c
lnShow:
  call lnEcho
  jr lnNext
lnEsc:
  call lnKey
  cp 'O'
  jr z,lnSeq
  cp '['
  jr nz,lnNext
lnSeq:
  call lnKey
  cp 64
  jr c,lnSeq
  jr lnNext

; Take the keys to Return, then ask for
; the whole statement again.

lnFull:
  call lnKey
  cp 13
  jr nz,lnFull
  jp INREDO
lnRub:
  ld a,(hl)
  or a           ; nothing to rub out?
  jr z,lnNext
  dec (hl)
  ld a,8
  call lnEcho
  ld a,32
  call lnEcho
  ld a,8
  jr lnShow

; Wait for a key, in A. HL survives.

lnKey:
  push hl
AT_LINE:
  call BkKey
  pop hl
  or a
  jr z,lnKey
  ret

; Send A as it is. HL survives.

lnEcho:
  push hl
  ld e,a
  ld c,6         ; direct console
  call BCALL
  pop hl
  ret

INQ:      DB    "? "
INQQ:     DB    "?? "
INLF:     DB    10
INREDOM:  DB    "?REDO FROM START"
          DB    13,10
INREDON   EQU   $-INREDOM
INXTRA:   DB    "?EXTRA IGNORED"
          DB    13,10
INXTRAN   EQU   $-INXTRA
INSYN:    DB    "?SYNTAX ERROR IN "
INSYNN    EQU   $-INSYN
INPROMP:  DW    0
INRET:    DW    0
INEXIT:   DW    0
INSP:     DW    0
INPTR:    DW    0
INTEXT:   DW    0
INSLOT:   DW    0
INPLEN:   DB    0
INLEFT:   DB    0
INLEN:    DB    0
INKIND:   DB    0
INTAKEN:  DB    0
INKEY:    DB    0
INRPEND:  DB    0
INBUF:    DS    82
