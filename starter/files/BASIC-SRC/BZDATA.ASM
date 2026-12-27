; DATA, READ and RESTORE. A DATA
; token points into the source. READ
; splits items in the original text.
; Longer numbers pass through
; the same parser as VAL. Bad text
; gives SYNTAX at the DATA
; line, a number too large OVERFLOW at
; the READ, and no item left OUT OF
; DATA at the READ.

; DATA run as a statement: its items
; are passed over.

xData:
  call tsLen
  rst $28

; RESTORE: the next READ takes the
; first item of the first DATA.

xRest:
  push hl
  call dtReset   ; from the start
  pop hl
  rst $28

; The search for DATA restarts at the
; first line. Main registers change.

dtReset:
  ld hl,(Win)
  ld (DtNextL),hl
  ld hl,DtZero   ; that line next
  ld (DtScan),hl
  ld hl,0        ; no items in hand
  ld (DtPtr),hl
  ret

; READ: each target in turn takes the
; next item, a string its text where
; it lies, which never moves, and a
; number its value, an integer floored
; by F32I16 as BASEC's code does.

xRead:
  call target    ; Rdadr and RdKind
  push hl        ; the source
  call dtItem    ; HL text, B length
  ld c,a         ; quoted or not
  ld a,(RdKind)
  cp 2           ; a string?
  jr z,rdStr
  ld a,c
  or a           ; quoted is text
  jp nz,dtSyn
  ld a,b
  or a           ; empty is 0
  jr z,rdZero
  call rdWhole   ; digits alone?
  jr nc,rdStore  ; converted
  ld de,RdVal    ; the value
  ld c,0         ; ASCII signs
  call F32DEC    ; HL, B after it

; Only spaces may follow the number.

rdSpace:
  ld a,b
  or a           ; all of it read?
  jr z,rdStore
  ld a,(hl)
  cp 32          ; a space?
  jp nz,dtSyn    ; else not a number
  inc hl
  dec b          ; one fewer
  jr rdSpace

rdZero:
  ld hl,0        ; the value 0
  ld (RdVal),hl
  ld (RdVal+2),hl

rdStore:
  ld hl,RdVal
  ld de,(Rdadr)  ; the target
  ld a,(RdKind)
  or a           ; an f32?
  jr nz,rdInt
  call copy4     ; stored
  jr rdNext

rdInt:
  call F32I16    ; floored, stored
  jr rdNext

; A string: a descriptor of the text,
; address 0 when it is empty.

rdStr:
  ld de,(Rdadr)
  ex de,hl       ; HL = the target
  ld (hl),b      ; the length
  inc hl
  ld a,b
  or a           ; empty?
  jr nz,rdsadr
  ld d,a         ; address 0
  ld e,a

rdsadr:
  ld (hl),e      ; the address
  inc hl
  ld (hl),d

rdNext:
  pop hl         ; the source
  ld a,(hl)
  cp ','         ; another target?
  jp nz,stmtEnd
  inc hl
  jr xRead

; Read up to four decimal digits and
; an optional minus as a signed word.
; Carry selects the decimal parser.

rdWhole:
  push hl
  push bc
  ld de,0        ; the value
  ld c,d         ; no minus
  ld a,(hl)
  cp '-'         ; a minus sign?
  jr nz,rwCount
  ld c,a         ; one, so far on 0
  inc hl
  dec b
  jr z,rwNo      ; a minus alone

rwCount:
  ld a,b
  cp 5           ; four digits at most
  jr nc,rwNo

rwDigit:
  ld a,(hl)
  sub '0'        ; a digit?
  jr c,rwNo
  cp 10          ; or above 9
  jr nc,rwNo
  call mulDigit
  inc hl
  djnz rwDigit
  ld a,d
  or e           ; zero?
  jr nz,rwSign
  ld a,c
  or a           ; -0?
  jr nz,rwNo

rwSign:
  ld a,c
  or a           ; negative?
  jr z,rwMake
  xor a
  sub e          ; 0 - DE
  ld e,a
  sbc a,a        ; less the borrow
  sub d
  ld d,a         ; DE = -DE

rwMake:
  ld (RdWord),de
  ld hl,RdWord   ; the word
  ld de,RdVal    ; as an f32
  call I16F32    ; exactly
  pop bc         ; B kept
  pop hl
  or a           ; NC: done
  ret

rwNo:
  pop bc
  pop hl
  scf            ; C: the parser's
  ret

; The target at HL, a variable or an
; element: its address in Rdadr, its
; kind in RdKind, 0 for an f32, 1 an
; integer and 2 a string. Return HL
; after it. Main registers change.

target:
  ld a,(hl)
  sub BZVAR      ; 0 to 5
  cp 6           ; a name?
  jp nc,synErr
  inc hl
  cp 3           ; an array?
  jr nc,tgArr
  ld (RdKind),a
  ld c,a         ; the kind
  ld a,(hl)      ; its slot
  inc hl
  push hl
  ld b,a
  ld a,c
  cp 2           ; a string?
  ld a,b
  jr z,tgStr
  rst $18        ; a number's cell
  jr tgSet

tgStr:
  call strCell   ; a string's cell

tgSet:
  ld (Rdadr),hl
  pop hl
  ret

; An element: its subscripts and the
; array module's AR_ADR.

tgArr:
  sub 3          ; 0 to 2
  ld (RdKind),a
  ld de,(RT_CTX+8)
  ld (TgTop),de  ; the slots in use
  ld a,(hl)      ; its slot
  inc hl
  push hl
  rst $18        ; HL = its cell
  ex (sp),hl     ; kept, HL = source
  call subS      ; B, DE = the first
  ld a,(RdKind)
  call elSize    ; C = the size
  ex (sp),hl     ; HL = the cell
  call AR_ADR    ; HL = the element
  ld (Rdadr),hl
  ld hl,(TgTop)  ; the subscripts'
  ld (RT_CTX+8),hl
  pop hl         ; the source
  ret

; The next item: HL at its text, B its
; length and A 1 when it was quoted or
; else 0. Spaces before an item go. An
; unquoted one runs to a comma or the
; DATA's end, a quoted one to its
; closing quote, after which only
; spaces may come. Main registers
; change.

dtItem:
  ld hl,(DtPtr)
  ld a,h
  or l           ; items in hand?
  call z,dtFind  ; else the next DATA
  ld a,(DtLeft)
  ld c,a         ; bytes left

diSkip:
  ld a,c
  or a           ; none left?
  jr z,diunq     ; an empty item
  ld a,(hl)
  cp 32          ; a space before?
  jr nz,diQuote
  inc hl
  dec c          ; one fewer
  jr diSkip

diQuote:
  cp 34          ; quoted?
  jr z,diquot

diunq:
  ld d,h
  ld e,l         ; DE = its text
  ld b,0         ; its length

diuLp:
  ld a,c
  or a           ; the DATA's end?
  jr z,diuEnd
  ld a,(hl)
  cp ','         ; the next item?
  jr z,diuEnd
  inc hl
  inc b          ; part of it
  dec c
  jr diuLp

diuEnd:
  xor a          ; unquoted
  jr didOne

diquot:
  inc hl         ; past the quote
  dec c
  ld d,h
  ld e,l         ; DE = its text
  ld b,0

diqLp:
  ld a,c
  or a           ; left open?
  jr z,diqsk
  ld a,(hl)
  inc hl
  dec c
  cp 34          ; the closing quote?
  jr z,diqsk
  inc b          ; part of the text
  jr diqLp

; Only spaces before the delimiter.

diqsk:
  ld a,c
  or a           ; the DATA's end?
  jr z,diqOk
  ld a,(hl)
  cp ','         ; the next item?
  jr z,diqOk
  cp 32          ; a space?
  jr nz,dtSyn
  inc hl
  dec c          ; one fewer
  jr diqsk

diqOk:
  ld a,1         ; quoted

; HL is at a comma, or C is 0 at the
; DATA's end. After a comma the next
; item is in this DATA, empty if none
; follows it.

didOne:
  push af
  ld a,c
  or a           ; the DATA's end?
  jr z,diLast
  inc hl         ; past the comma
  dec c
  ld (DtPtr),hl  ; the next item
  ld a,c
  ld (DtLeft),a
  jr diRet

diLast:
  ld hl,0        ; none in hand
  ld (DtPtr),hl

diRet:
  ex de,hl       ; HL = the text
  pop af
  ret

; Find the next DATA, from DtScan in
; the line before DtNextL. Return HL
; at its items, with DtLeft their
; length. None left is OUT OF DATA.
; Main registers change.

dtFind:
  ld hl,(DtScan)

dfLoop:
  ld a,(hl)
  or a           ; the line's end?
  jr z,dfLine
  cp $83         ; DATA?
  jr z,dfHit
  call tokSkip   ; past this token
  jr dfLoop

dfLine:
  ld hl,(DtNextL)
  ld a,(hl)
  or a
  jr nz,dfShort
  inc hl
  ld a,(hl)
  or a
  jr z,dfOut
  inc hl
dfShort:
  inc hl
  ld c,(hl)
  inc hl
  ld b,(hl)
  inc hl
  ld (DtCurN),bc
  push hl
  ld hl,(DtNextL)
  call rowAfter
  ld (DtNextL),hl
  pop hl
  ld a,b
  inc a
  jr z,dfLine
  jr dfLoop

dfHit:
  ld de,(DtCurN)
  ld (DtLNum),de
  inc hl         ; past DATA
  ld a,(hl)
  ld (DtLeft),a
  call refAddr
  ld (DtScan),hl
  ex de,hl
  ret

; None left: so too for later READs.

dfOut:
  ld hl,DtZero
  ld (DtScan),hl
  call rtMsg
          DB    4

; SYNTAX at the DATA's line, as BASEC's
; READ reports text that is no number.

dtSyn:
  ld hl,(DtLNum)
  ld (RT_CTX),hl
  jp synErr

DtZero    EQU   oneF
DtLeft    EQU   RT_CTX+14

; HL starts at a literal and returns
; at the next token. B counts bytes
; from DE. Short text follows inline.
litText:
  inc hl
  ld a,(hl)
  ld b,a
refAddr:
  inc hl
  ld d,h
  ld e,l
  push bc
  call litEnd
  pop bc
  ret

; INPUT, with or without a prompt and
; its semicolon: the input module's
; IN_START, then IN_ITEM for each
; target and IN_END, as BASEC's code
; calls them. A bad item restarts at
; the return from IN_START, so the
; targets are read again from InList.
; A blank line leaves at inSkip.

xInput:
  ld b,0         ; no prompt
  ld a,(hl)
  cp BZSTR
  jr nz,xInNoPr
  call litText
  ld (InPrm),de
  ld a,';'       ; required after it
  call expect

xInNoPr:
  ld (InList),hl
  ld hl,(InPrm)
  ld de,inSkip   ; a blank line's exit
  call IN_START  ; a line read
  ld hl,(InList)

xInLoop:
  call target    ; Rdadr and RdKind
  ld (Incur),hl
  call inSlot    ; DE, A for the call
  call IN_ITEM   ; into the slot
  call inStore   ; and to the target

xInNext:
  ld hl,(Incur)
  ld a,(hl)
  cp ','         ; another target?
  jr nz,xInEnd
  inc hl
  jr xInLoop

xInEnd:
  call IN_END    ; extra ignored
  xor a
  ld (Route),a
  ld hl,(Incur)
  rst $28

%include "GETKEY.ASM"
