; One source line becomes a tokenised
; program line in one pass. A program
; line is a word, its length with this
; header, a word, its number, its tokens
; and a zero. Keywords and operators are
; the compiler's tokens, 80h and up, so
; BAZ and BASEC read a file alike. Bytes
; below 20h mark the rest:

;   01h to 07h and a slot: a name, by
;     kind: f32, integer, string, the
;     three arrays in that order, FN
;   08h and a word: a whole number up to
;     32767
;   0Ah, length and up to two bytes
;     or a pointer for longer text
;   83h, DATA length and pointer
;   0Ch, a length and bytes: any other
;     number as written, read when run
;   DEF and 18 bytes for FN or CALL

; Spaces go, and so does a REM and the
; rest of its line. A D0h before a
; number marks a negative &H constant,
; as the compiler's crunch writes it.

; The rules are crunch's and NAMEKEY's:
; a keyword is tried at each letter not
; in a string, DATA or REM, even inside
; a name, and a name's spaces are
; skipped. KTAB makes the try cheap: a
; byte for each first letter and each
; possible second, set when a keyword
; begins with the pair.

; At each Run the source stays below
; the tokens. Four-byte name entries
; grow down from the TPA ceiling, then
; give way to strings during execution.

bzLine:
  xor a          ; no CALL yet
  ld (CallMd),a

  call tdSpace
  cp 13
  jp z,pkRaw     ; keep blank rows
  sub '0'
  cp 10
  jr c,blNum
  call pkClsQ
  jp nz,pkRaw    ; classic import warns
  ld de,$FA00    ; no source number
  jr blBody
blNum:
  call digits
  jp c,pkRaw     ; beyond 63999
  call tkNumBnd
blBody:
  push hl        ; the body
blFirst:
  ld a,(hl)
  cp 32
  jp c,pkRaw     ; none: SYNTAX
  ld hl,(PkBody)
  ld (hl),e      ; the line number
  inc hl
  ld (hl),d
  inc hl
  ex de,hl       ; DE writes tokens
  pop hl         ; the body

; Walk the body, writing each token at
; DE, to the line's end.

  ld (PkAt),de
tkLoop:
  call pObserve
  ld a,(hl)
  cp 'A'         ; a letter or above
  jr nc,tkHigh
  cp '0'         ; digits to @
  jr nc,tkMid
  cp 32          ; a space
  jr z,tkSkip
  jp c,tkCtrl    ; a control byte
  cp 34          ; a string
  jp z,tkStr
  cp '.'         ; a number from its
  jp z,tkNum     ; point
  cp '&'         ; &H
  jp z,tkHex
  cp 39          ; comment in spelling
  jp z,tkEol     ; only
  cp '*'         ; below the operators
  jr c,tkCopy
  cp ','         ; a comma
  jr z,tkCopy
  ld c,$AC
  cp '*'
  jr z,tkOp
  sub '+'
  srl a
  add a,$AA
  cp $AC
  jr nz,tkCopy
  inc a          ; / is ADh
  jr tkCopy

; Digits to @: a number, ? for PRINT,
; < = and > as tokens, and the rest
; copied.

tkMid:
  cp '9'+1       ; a digit
  jp c,tkNum
  cp ':'         ; a statement ends
  jp z,tkColon
  cp '<'         ; : and ;
  jr c,tkCopy
  ld c,$99       ; PRINT
  cp '?'
  jr z,tkOp
  jr nc,tkCopy   ; @
  ; < = > descend from B3h.
  cpl
  add a,$F0
  jr tkCopy

; Write the token in C.

tkOp:
  ld a,c         ; the token

; Write the byte in A as it is.

tkCopy:
  ld (de),a
  inc de         ; written

tkSkip:
  inc hl         ; the next byte
  ld a,(hl)
  cp 32
  jr z,tkSkip
  jr tkLoop

; A letter and above: letters fold to
; upper case, ^ is its token, the rest
; are copied, and a byte from 80h is
; refused.

tkHigh:
  cp 'Z'+1       ; upper case
  jr c,tkAlpha
  cp 'a'         ; [ to `
  jr c,tkPunCt
  cp 'z'+1       ; lower case
  jr nc,tkTop
  sub 32         ; folded
  jr tkAlpha

tkPunCt:
  cp '^'
  jr z,tkCaret
  cp '_'
  jp z,pkRaw     ; stray _
  jr tkCopy      ; [ \ ] `
tkCaret:
  ld c,$AE       ; the ^ token
  jr tkOp

tkTop:
  or a           ; from 80h?
  jp m,pkRaw
  jr tkCopy      ; { | } ~ and DEL

; A letter, upper case in A: a keyword,
; if one begins here, or a name.

tkAlpha:
  ld (PkName),hl ; word start in PkSrc
  push af        ; the letter
  push de        ; kWord uses DE
  call kWord     ; A = its token
  pop de
  jr c,tkNameA   ; none does
  pop bc         ; drop the letter
  cp $E4         ; reserved loop words
  jp nc,pkRaw
  cp $E3         ; only at row start
  jr nz,tkKw
  ld a,(PkPrev)
  or a
  jp nz,pkRaw
  ld a,$E3
tkKw:
  call tkLower   ; lowercase keyword
  ld c,a
  call pkClsQ
  call nz,tkClsPre
  ld a,c
  cp $96         ; DEF: DEFINT and
  jr nz,tkNotDef
  call tkDefTy
  jp z,tkLoop
tkNotDef:
  ld c,a
  call pkClsQ
  call nz,tkClsPst
  ld a,c
  cp $83         ; DATA
  jr z,tkData
  cp $8F         ; REM
  jr z,tkRem
  cp $A5         ; FN
  jp z,tkFn
  cp $CC
  call z,tkNoCall
  cp $D8
  call z,tkIsCall
  ld (de),a      ; the keyword
  inc de
  cp $96
  jp nz,tkLoop
  ld b,18
tkBodyB:
  xor a

tkBZero:
  ld (de),a      ; zero until used
  inc de
  djnz tkBZero
  jp tkLoop

tkNameA:
  pop af         ; the letter
  ld c,0         ; a plain name
  jp tkName

; Open normalises LF and CR LF to CR.
; The editor also accepts tabs.

tkCtrl:
  cp 9           ; a tab
  jp z,tkSkip

; edToken checked the source length
; before scanning. Finish the token
; header with its size including zero.

tkEol:
  call pkLast
  call blkPack
  xor a
  ld (de),a
  inc de
  ld (PkTail),de
  ret

; Keep short strings inline. Longer
; strings and DATA share the original
; text until control returns to Edit.
; Save the start while HL scans.

tkStr:
  inc hl
  push hl
  ld c,0
tkSLoop:
  ld a,(hl)
  cp 34          ; the closing quote
  jr z,tkSClose
  cp 32          ; a control byte
  jp c,pkRaw
  or a           ; from 80h?
  jp m,pkRaw
  inc hl
  inc c          ; one more
  jr tkSLoop

tkSClose:
  inc hl         ; past the quote

tkSend:
  ld a,BZSTR
  ld (de),a
  inc de
  ld a,c
tkRef:
  ld (de),a
  inc de
  ex (sp),hl     ; first character
  ld b,0
  or a
  jr z,tkAfter
  ldir
tkAfter:
  pop hl         ; after the literal
  jp tkLoop

; REM: the rest of the line goes, but
; its bytes must still be ASCII.

tkRem:
  ld (PkPrev),a
  ld (de),a
  inc de
pkRem:
  ld a,(hl)
  cp 13
  jr z,tkEol
  ld (de),a
  inc de
  inc hl
  jr pkRem

; Quotes protect embedded colons.
tkData:
  push hl        ; start of items
  ld bc,0        ; C length, B quotes
tkDLoop:
  ld a,(hl)
  cp 32          ; a control byte
  jr c,tkDEnd    ; ends it
  or a           ; from 80h?
  jp m,pkRaw
  cp 34          ; a quote flips
  jr nz,tkDColon
  inc b          ; quoting
  jr tkDKeep

tkDColon:
  cp ':'         ; a colon outside
  jr nz,tkDKeep  ; quotes ends DATA
  bit 0,b
  jr z,tkDEnd

tkDKeep:
  inc hl
  inc c
  jr tkDLoop

tkDEnd:
  bit 0,b
  jp nz,pkRaw
  ld a,$83
  ld (de),a
  inc de
  ld a,c
  jr tkRef

; FN, then its name as kind 6.

tkFn:
  ld (de),a      ; the FN token
  inc de

  call tdSpace
  call upper
tkFnUp:
  cp 'A'         ; a letter?
  jp c,pkRaw
  cp 'Z'+1
  jp nc,pkRaw
  push af
  push de
  push hl
; FN names stay whole even in /C.
; Search past ELSE and CONT for the
; longer reserved word. Restore the
; import mode without changing carry.
  ld c,a
  ld a,(KwMode)
  push af
  xor a
  ld (KwMode),a
  ld a,c
  call kWord
  pop bc
  ld a,b
  ld (KwMode),a
  jr c,tkFnOk
; TAB(, KEY( and SPC( include the
; opening delimiter. FN owns it here.
  dec hl
  ld a,(hl)
  cp '('
  jr z,tkFnOk
; ERR and DEF can be the prefix of
; a compound in the statement scan.
  inc hl
  ld a,(hl)
  call isIdent
  jp nc,pkRaw
tkFnOk:
  pop hl
  pop de
  pop af
  ld c,6         ; a function

; A name, its first letter in A, upper
; case, at HL. C is 6 for FN's, else 0.
; Letters, digits and underscores follow,
; up to 16 characters. Longer names are
; rejected without truncation. Then $ or
; %, and ( for an array.

tkName:
  ld (PkName),hl
  ld (CvOut),de  ; the writer
  ld e,a         ; first letter (upper)
  call tkCName   ; 7 for CALL's
  ld (FKind),a   ; 6 for FN
  ld b,1         ; length so far
  inc hl

tkNLoop:
  ld a,(hl)
  call isIdent
  jr nc,tkNEnd
  call pkClsQ
  jr z,tkNKeep
  ld a,(FKind)
  cp 6           ; FN name stays whole
  jr z,tkNKeep
  ld a,(hl)
  call upper
  cp 'A'
  jr c,tkNKeep
  cp 'Z'+1
  jr nc,tkNKeep
  push bc
  push de
  push hl
  call kWord     ; classic keyword ends name
  pop hl
  pop de
  pop bc
  jr c,tkNKeep
  cp $E3         ; no new classic split
  jr c,tkNEnd
tkNKeep:
  inc b
  ld a,b
  cp 17          ; past 16 chars?
  jp nc,pkLongN
  inc hl
  jr tkNLoop

; Its suffix and kind, then the slot.

tkNEnd:
  ld a,b
  ld (NameLen),a
  ld a,(FKind)
  or a           ; FN's name?
  jr nz,tkNSlot
  ld a,(hl)
  call tkLabel
  ld a,(hl)
  ld c,2         ; a string
  cp '$'
  jr z,tkNsuf
  dec c          ; an integer
  cp '%'
  jr z,tkNsuf
  push hl        ; the default kind
  ld a,e
  sub 'A'
  ld l,a         ; its letter
  ld h,0
  ld bc,DefTab
  add hl,bc      ; its letter's entry
  ld c,(hl)
  pop hl
  dec hl         ; no suffix to pass

tkNsuf:
  inc hl         ; past the suffix

  call tdSpace
tkNArr:
  cp '('         ; an array?
  ld a,c         ; the kind
  jr nz,tkNKind
  add a,3        ; kinds 3 to 5

tkNKind:
  ld (FKind),a

; Write the marker for the kind and the
; name's slot.

tkNSlot:
  call tkReg     ; a CALL register?
  jp z,tkLoop
  push hl        ; the source
  call bzTFind   ; A = its slot
  ld b,a
  ld a,(FKind)
  cp 7           ; a call name is
  jr nz,tkNMark  ; marked as FN's
  dec a

tkNMark:
  inc a          ; the marker, 1 to 7
  ld de,(CvOut)
  ld (de),a
  inc de
  ld a,b         ; the slot
  ld (de),a
  inc de
  pop hl         ; the source
  jp tkLoop

; Only a leading name can define a label.
; A then or else may start an assignment.
tkLabel:
  call pkClsQ
  ret nz
  push hl
  call tdSpace
  ld b,a
  pop hl
  ld a,(PkDest)
  or a
  jr nz,tkBranch
  ld a,(PkPrev)
  or a
  ret nz
  ld a,b
  cp ':'
  ret nz
  jr tkNamed
tkBranch:
  ld a,b
  cp '='
  ret z
  cp '('
  ret z
  cp '$'
  ret z
  cp '%'
  ret z
tkNamed:
  pop bc         ; finish this name here
  push hl
  ld a,$80       ; separate name kind
  ld (FKind),a
  call bzTFind
  ld e,a
  ld d,$FA
  ld a,(PkDest)
  or a
  ld hl,(CvOut)
  jp nz,pkNamed
  ld (hl),18     ; skip one byte at Run
  inc hl
  ld (hl),1
  inc hl
  ld (hl),e
  jp pkNext

; HL starts at a digit. Spaces and tabs
; may separate digits. Return the value
; in DE, carry for more than 63999.
digits:
  ld de,0
digNext:
  call tdSpace
  sub '0'
  cp 10
  ret nc
  ld c,a
  ld a,d
  cp $19
  ccf
  ret c
  ld a,c
  call mulDigit
  inc hl
  jr digNext

; A number. A whole one up to 32767
; becomes 08h and a word. Any other, one
; with a point or an exponent or larger,
; is kept as written after 0Ch and a
; length. Spaces among the digits are
; skipped, as BASIC does. An E that
; begins a keyword, such as ELSE, ends
; it, as crunch has it.

tkNum:
  ld (CvOut),de  ; the writer
  ld (NStart),hl
  call digits
  jr c,tkNText

; The digits end: a point, an exponent
; or a value past 32767 keeps the text.

tkNDone:
  ld a,(hl)
  cp '.'         ; a point
  jr z,tkNText
  call tkIsE     ; an exponent?
  jr z,tkNText
  call tkNumBnd
  ld a,(PkDest)
  or a
  jp nz,pkInt
  bit 7,d        ; past 32767?
  jr nz,tkNText
  jp pkInt

; Keep the number as written, from its
; start.

tkNText:
  ld hl,(NStart)
  ld de,(CvOut)
  ld a,BZNUM
  ld (de),a      ; the marker
  inc de
  ld (LenPl),de  ; its length's place
  inc de
  ld c,0         ; the length so far
  ld b,c         ; no point or E yet

; Copy the number's text: digits and
; spaces, one point before any E, and
; one E with an optional sign.

tkTLoop:
  ld a,(hl)
  cp 32          ; a space
  jr z,tkTKeep
  cp '0'
  jr c,tkTPoint
  cp '9'+1       ; a digit
  jr c,tkTKeep
  call tkIsE     ; an exponent?
  jr nz,tkTDone
  bit 1,b        ; one already?
  jr nz,tkTDone
  set 1,b        ; the E
  ld a,'E'
  ld (de),a      ; written folded
  inc de
  inc hl
  inc c          ; one more
  ld a,(hl)
  cp '+'         ; its sign
  jr z,tkTKeep
  cp '-'
  jr z,tkTKeep
  jr tkTLoop

tkTPoint:
  cp '.'         ; a point?
  jr nz,tkTDone
  ld a,b
  or a           ; after a point or E?
  jr nz,tkTDone
  set 0,b        ; the point
  ld a,'.'

tkTKeep:
  ld (de),a      ; kept
  inc de
  inc hl
  inc c          ; one more
  jr tkTLoop

; Four bytes at least, zeros put in
; front, so the value can be written
; over the text when it is first worked
; out: 0Eh, the length, the f32 and the
; rest of the text.

tkTDone:
  call tkNumBnd
  push hl        ; the source
  ld hl,(LenPl)
  ld (hl),c
  pop hl
  ld b,4
  jp tkBodyB

; In symbolic mode, reject a number
; touching a letter, digit or '_' with
; no space or tab between them. In
; classic mode, insert a separating
; space into PkSrc.
; Preserves BC, DE and HL; AF changes.

tkNumBnd:
  ld a,(hl)
  call isIdent
  ret nc         ; space, punct or CR
  dec hl
  ld a,(hl)
  inc hl
  cp 32
  ret z          ; space separated
  cp 9
  ret z          ; tab separated
  call pkClsQ
  jp z,pkRaw     ; symbolic rejects
; Classic input falls through.

; Insert ' ' at HL in PkSrc and step HL
; past it. Preserves AF, BC, DE.
; Rejects as raw if line would pass 255.

tkInsSp:
  push af
  push bc
  push de
  ex de,hl       ; DE = insert point
  ld hl,(PkEndIn)
  ld bc,PkSrc+256
  or a
  sbc hl,bc
  jp nc,pkRaw    ; would exceed 255
  add hl,bc      ; HL = PkEndIn
  push hl
  inc hl
  ld (PkEndIn),hl
  dec hl
  call pDiffBC
  pop de         ; DE = old PkEndIn (dst)
  ld h,d
  ld l,e
  dec hl         ; HL = old last (src)
  lddr
  ex de,hl       ; HL = insert point
  ld (hl),32
  inc hl         ; past inserted space
  pop de
  pop bc
  pop af
  ret

; Classic leading word boundary before
; a matched keyword (except OR of ERROR).
; C = token. Preserves C and DE.

tkClsPre:
  push hl
  push bc
  ld a,c
  ld hl,ImpUns
  ld bc,11
  cpir
  jr nz,impOk
  ld hl,ImpWarn
  set 2,(hl)
impOk:
  pop bc
  pop hl
  ld a,c
  cp $B0         ; OR after ERR?
  jr nz,tkPreChk
  ld a,(PkPrev)
  cp $D3
  ret z
tkPreChk:
  push hl
  ld hl,(PkName)
  dec hl
  ld a,(hl)
  inc hl
  call isIdent
  call c,tkInsSp
  pop hl
  ret nc
  inc hl         ; HL += 1
  ret

; Classic trailing word boundary after a
; matched keyword (except ERR before OR).
; For REM/DATA leave HL at the space.
; C = token. Preserves C and DE.

tkClsPst:
  dec hl
  ld a,(hl)
  inc hl
  cp '('         ; TAB(, SPC( or KEY(
  jr nz,tkEndKw
  push hl
  ld hl,PkNest
  inc (hl)
  pop hl
  ret
tkEndKw:
  cp 'A'         ; $ or # ends a word
  ret c
  ld a,(hl)
  call isIdent
  ret nc
  ld a,c
  cp $D3         ; ERR of ERROR?
  jr nz,tkPostSp
  ld a,(hl)
  call upper
  cp 'O'
  jr nz,tkPostSp
  inc hl
  ld a,(hl)
  dec hl
  call upper
  cp 'R'
  ret z
tkPostSp:
  call tkInsSp
  ld a,c
  cp $8F         ; REM keeps space
  jr z,tkPostBk
  cp $83         ; DATA keeps space
  ret nz
tkPostBk:
  dec hl
  ret

%include "BZTOK2.ASM"

; Prefix a stand-alone block row with a
; tag and four disposable link bytes.
blkPack:
  call pkClsQ
  ret nz
  ld hl,(PkBody)
  inc hl
  inc hl
  call pCmpPair
  ret nc
  ld a,(hl)
  cp $CC
  jr z,blkRead
  cp $80
  jr nz,blkIf
  ld a,(PkPrev)
  cp $8B
  ret nz
  jr blkRead
blkIf:
  cp $E3         ; ELSEIF
  jr z,blkRead
  cp $8B
  ret nz
  ld a,(PkPrev)
  cp $A7
  ret nz
  ld a,(PkPass)
  dec a
  ret nz
blkRead:
  call blkTry
  jp nc,LkPack
; Restore names before cancelling a
; possible save of this dirty draft.
  call pkUndo
  jp ioAbortE
