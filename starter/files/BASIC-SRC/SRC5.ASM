onNone:
  ex de,hl       ; after the list
  rst $28

; The list of lines at HL: HL the
; reference chosen by C, from 1, or 0
; for none, and DE after the list. A
; reference that is not a line is
; SYNTAX. AF, C, DE and HL change.

onPick:
  ld de,0        ; none chosen

onPLp:
  ld a,(hl)
  cp BZINT       ; a line number
  jr z,onPRef
  cp BZLADDR     ; or its address
  jr z,onPRef
  cp BZNUM       ; or one as text
  jp nz,synErr

onPRef:
  dec c          ; this one?
  jr nz,onPSkip
  ld d,h
  ld e,l         ; chosen

onPSkip:
  call tokSkip   ; past it
  ld a,(hl)
  cp ','         ; another?
  jr nz,onPEnd
  inc hl
  jr onPLp

onPEnd:
  ex de,hl       ; HL chosen, DE after
  ret

; RETURN resumes the newest GOSUB.

xReturn:
  call atEnd     ; nothing after it
  jp nz,synErr
  jp popSub

; Run-time errors, raised as BAZC's
; code raises them: HL the line, DE the
; message and B its length, then the
; transfer module's GORAIS, which
; prints it, or takes ON ERROR's path.

unDefErr:
  ld de,MsgUndef
  ld b,MSGUNDLN
  jr rtError     ; raise it

synErr:
  ld de,MsgSynt
  ld b,MSGSYNLN-10
  jr rtError

typeErr:
  ld de,MsgType
  ld b,MSGTYPLN
  jr rtError     ; raise it

outMem:
  ld de,MsgOutM
  ld b,MSGOUTLN
  jr rtError

notImpl:
  ld de,MsgNotI
  ld b,MSGNOTLN

rtError:
  set 7,b        ; append the suffix
  ld hl,(RT_CTX)
  jp GORAIS

          DB    8
MsgUndef: DB    "?UNDEF'D STATEMENT"
MSGUNDLN  EQU   $-MsgUndef
          DB    2
MsgSynt:  DB    "?SYNTAX ERROR IN "
MSGSYNLN  EQU   $-MsgSynt
          DB    0
MsgNotI:  DB    "?NOT IMPLEMENTED"
MSGNOTLN  EQU   $-MsgNotI
          DB    7
MsgOutM:  DB    "?OUT OF MEMORY"
MSGOUTLN  EQU   $-MsgOutM
          DB    13
MsgType:  DB    "?TYPE MISMATCH"
MSGTYPLN  EQU   $-MsgType
Space:    DB    " "
