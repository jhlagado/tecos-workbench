INREDO:
  ld a,(Route)
  or a
  jp nz,ioError
  ld hl,INREDOM  ; REDO FROM START
  ld b,INREDON
  call RT_PRINT
  ld sp,(INSP)   ; the caller's stack
  call INASK     ; ask again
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

IN_END:
  call INRCHK    ; a REDO pending?
  call INWHITE   ; A = next byte
  ret z          ; nothing left
  ld hl,INXTRA   ; EXTRA IGNORED
  ld b,INXTRAN
  jp RT_PRINT

; Skip spaces. Return A, the next byte,
; and Z at the line's end. A zero byte
; in the line returns NZ and A = 0. B,
; DE and HL may change.

INWHITE:
  ld a,(INLEFT)  ; bytes unread
  or a           ; the line's end?
  ret z
  ld hl,(INPTR)
  ld a,(hl)      ; the next byte
  cp 32          ; a space?
  jr nz,INSKNZ
  call INADV     ; skip it
  jr INWHITE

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

IN_GET:
  ld (INDEST),de
  ld (INKIND),a  ; kind wanted
  ld a,(Route)
  or a
  jr z,getLocal
  call ioByte
  ld b,a
  ld a,(Route)
  cp 2
  ld a,b
  jr z,getStore
  cp 26
  jp z,ioError
  jr getStore
getLocal:
  call getPoll
getStore:
  ld (INKEY),a   ; the key, or 0
  ld b,a
  ld a,(INKIND)  ; kind wanted
  or a           ; a number wanted?
  jr z,INGNUM
  ld a,b         ; the key
  or a           ; none: ""
  ld hl,INKEY    ; its byte
  ld de,(INDEST)
  ld b,1         ; one byte
  jr nz,INGSTR
  ld a,(Route)   ; serial NUL is data
  or a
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
  ld de,(INDEST)
  ld l,a
  ld h,0
  jp ipValue     ; A as f32

INGSYN:
  jp synErr

INQ:      DB    "? "
INQQ:     DB    "?? "
INREDOM:  DB    "?REDO FROM START"
          DB    13,10
INREDON   EQU   $-INREDOM
INXTRA:   DB    "?EXTRA IGNORED"
          DB    13,10
INXTRAN   EQU   $-INXTRA

; Wait for the next key of the program.
getMore:
  call getPoll
  or a
  jr z,getMore
  ret

; Shared console poll for GET and INKEY$.
getPoll:
  ld a,(KeyCount)
  or a
  jr z,keyFresh
  dec a
  ld (KeyCount),a
  ld c,a
  ld b,0
  ld a,(KeyBuf)
  ret z
  push hl
  ld hl,KeyBuf+1
  ld de,KeyBuf
  ldir
  pop hl
  ret
keyFresh:
  call rawPoll
  cp 3
  jp z,brStop
  ret
