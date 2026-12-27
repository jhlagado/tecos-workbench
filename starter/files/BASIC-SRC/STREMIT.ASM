; String steps for F32LET.ASM's code.
; A string's temporary, like a
; number's, is its stack place's slot
; payload, marked C0h plus the place on
; the compile-time stack. The string
; module's entries take slot payloads,
; and any of them that makes a string
; may run the collector, whose roots are
; the slots below the slot top tagged 1.
; So before such a call fTags tags each
; live place, 1 for a string temporary
; and 2, a word, for anything else, as
; its slot may hold any bytes, and moves
; the slot top past them; F32LET.ASM
; resets it, RST 5, after the value.

; Tag each place below RGPOS for the
; collector and set the slot top to
; slot RGPOS: LD A,1 or LD A,2 when the
; tag changes, LD (tag),A, then LD HL,
; LD (evalTop),HL. Main registers
; change.

fTags:
  ld a,(FNMODE)  ; a DEF body may not
  or a           ; make strings
  jp nz,fbTags
  inc a
  ld (PSMADE),a
  ld bc,$00FF    ; place 0, A unknown

.tglp:
  ld a,(RGPOS)   ; all tagged?
  cp b
  jr z,.tgtop
  ld a,b         ; this place's entry
  ld hl,RGSTART
  call rgIdx
  ld a,(hl)
  and $C0        ; a string temporary?
  cp $C0
  ld a,1         ; tag 1
  jr z,.tgv
  inc a          ; else 2

.tgv:
  cp c           ; A holds it?
  jr z,.tgst     ; yes
  ld c,a         ; now it will
  rst $18        ; LD A,tag
  DB 1,$3E
  ld a,c         ; the tag
  rst $08        ; emitted

.tgst:
  push bc        ; place and tag
  ld a,b         ; its slot's tag
  call fTAddr    ; DE = its payload
  dec de         ; its tag
  ld a,$32       ; LD (tag),A
  rst $28
  pop bc
  inc b          ; the next place
  jr .tglp

.tgtop:
  call fTAddr    ; slot RGPOS's payload
  dec de         ; its start
  call ldHlw        ; LD HL,slot
  ld a,$22       ; LD (evalTop),HL
  ld de,RT_CTX+8
  jp emitRt      ; with the console

; A string step, operation A, for
; f32Emit: a variable or literal waits
; on the stack as a record, INKEY$ is
; made at once, and +, a relation and
; a function work on their operands'
; temporaries. Main registers change.

fStr:
  ld e,a         ; the operation
  call setGo     ; transfer for errors
  ld a,e
  cp RG_SKEY     ; INKEY$?
  jr z,fsKey
  cp RG_SCAT     ; +?
  jr z,fsCat
  cp RG_SREL     ; a relation?
  jp z,fsRel
  cp RG_SFN      ; a function?
  jp z,fsFn
  cp RG_FN       ; FN?
  jp z,fsFnc
  ld a,(RGI)     ; a variable or a
  jp fPush       ; literal, as itself

; INKEY$ into its place's temporary, LD
; DE,Tk, CALL ST_KEY.

fsKey:
  call fTags     ; the live places
  ld a,(RGPOS)   ; Tk
  call fTAddr
  ld a,$11       ; LD DE,Tk
  rst $28
  ld de,SR_KEY   ; CALL ST_KEY
  call fsCall

; Push the string temporary at place
; RGPOS. Main registers but BC change.

fsPush:
  ld a,(RGPOS)   ; k
  or $C0         ; a string
  jp fPush

; + : the left in Tk, the right by its
; address, a variable's cell, else in
; T(k+1), the places tagged, then LD
; HL,Tk, LD DE,right, CALL ST_CAT.

fsCat:
  call fsTwo     ; HL = Tk, DE = right
  push de        ; kept
  push hl
  call fTags     ; the live places
  pop de         ; LD HL,Tk
  call ldHlw
  pop de         ; LD DE,right
  ld a,$11
  rst $28
  call fsPop2    ; RGPOS = k
  ld de,SR_CAT   ; CALL ST_CAT
  call fsCall
  jr fsPush      ; a string at k

; A relation: as +, but ST_CMP, with LD
; A,mask, makes no string: the left
; slot becomes the number -1 or 0.

fsRel:
  call fsTwo     ; HL = Tk, DE = right
  push de
  ex de,hl
  call ldHlw        ; LD HL,Tk
  pop de
  ld a,$11       ; LD DE,right
  rst $28
  call fsPop2    ; RGPOS = k
  ld a,(RGI)     ; this record
  call rgValA    ; E = its mask
  ld a,$3E       ; LD A,mask
  rst $08
  ld a,e
  rst $08
  ld de,SR_CMP   ; CALL ST_CMP
  call fsCall
  ld a,(RGPOS)   ; a number at k
  or $80
  jp fPush

; The two operands of + or a relation:
; the left put in Tk and pushed back as
; a string; the right pushed back as a
; record when it is a variable, else in
; T(k+1) as a string. HL = Tk and DE
; the right's address. Main registers
; change.

fsTwo:
  call fPop      ; the right
  push af
  call fPop      ; the left
  call fLeft     ; into Tk
  call fsPush    ; a string at k
  pop af         ; the right
  bit 7,a        ; a temporary?
  jr nz,.twt     ; as it is
  push af
  rst $10      ; a variable?
  cp RG_SVAR
  pop bc
  ld a,b
  jr z,.twv      ; by its cell
  ld a,(RGPOS)   ; else into T(k+1)
  ld c,a
  ld a,b
  call fMat
  call fsPush    ; a string at k+1
  jr .twa

.twv:
  call fPush     ; the record again
  ld a,(RGPOS)   ; its place
  dec a
  push af
  ld a,b         ; the record
  call rgCell    ; DE = its cell
  pop af
  jr .twl

.twt:
  call fPush     ; the temporary again

.twa:
  ld a,(RGPOS)   ; T(k+1)
  dec a
  call fTAddr    ; DE = it

.twl:
  push de        ; the right's address
  ld a,(RGPOS)   ; Tk
  sub 2
  call fTAddr
  ex de,hl       ; HL = Tk
  pop de
  ret

; Drop the two operands: RGPOS less 2.
; A and HL change.

fsPop2:
  ld hl,RGPOS
  dec (hl)
  dec (hl)
  ret

; CALL the string module's entry at
; offset DE, the module selected. A, DE
; and HL change.

fsCall:
  ld a,1         ; the string module
  ld (MODSTR),a
  ld hl,(NOUTSTR)
  jp callRel

; A function, its n arguments at places
; p to p + n - 1, a byte argument
; already a checked word in its
; temporary, as fSubX left it.

fsFn:
  ld a,(RGI)     ; this record
  call rgValA    ; E token, D count
  ld a,(RGPOS)   ; p
  sub d
  ld (RGPOS),a
  ld a,e         ; the token
  cp $C3         ; LEN?
  jp z,fsLen
  cp $C6         ; ASC?
  jp z,fsLen
  cp $C5         ; VAL?
  jp z,fsVal
  cp $C7         ; CHR$?
  jp z,fsChr
  cp $C4         ; STR$?
  jp z,fsStr
  cp 222         ; HEX$?
  jp z,fsHex
  cp $D1         ; STRING$?
  jp z,fsStg
  cp $C2         ; PEEK?
  jp z,fsPeek
  cp $CE         ; INP?
  jp z,fsInp
  cp $B9         ; POS?
  jp z,fsPos
  cp $B8         ; FRE?
  jp z,fsFre
  cp $D3         ; ERR?
  jp z,fsErr
  cp $D4         ; ERL?
  jp z,fsErr
  cp $DB         ; VARPTR?
  jp z,fsVar
  cp $E0         ; KEY
  jp z,waKey

; LEFT$, RIGHT$ and MID$: the string in
; Tp, then LD HL,Tp, LD DE,T(p+1), LD
; A,mode, CALL ST_SUB: 0 LEFT$, 1
; RIGHT$, 2 MID$ with a length, 3
; without.

  push de        ; token and count
  call fsArg0    ; Tp, a string
  pop de
  push de
  ld a,(RGPOS)   ; past the arguments
  add a,d
  ld (RGPOS),a
  call fTags     ; the live places
  pop de         ; token and count
  ld a,(RGPOS)   ; back to p
  sub d
  ld (RGPOS),a
  ld a,e
  sub $C8        ; 0 LEFT$, 1 RIGHT$
  cp 2           ; MID$?
  jr c,.ssa      ; no
  ld a,d         ; three arguments?
  cp 3
  ld a,2         ; with a length: 2
  jr z,.ssa
  inc a          ; without: 3

.ssa:
  push af        ; the mode
  call fsHlP     ; LD HL,Tp
  ld a,(RGPOS)   ; LD DE,T(p+1)
  inc a
  call fTAddr
  ld a,$11
  rst $28
  pop af         ; LD A,mode
  ld e,a         ; the mode
  ld a,$3E       ; LD A,n
  rst $08
  ld a,e         ; n
  rst $08
  ld de,SR_SUB   ; CALL ST_SUB
  call fsCall
  jp fsPush      ; a string at p

; LEN and ASC: LD HL,Tp, CALL ST_LEN or
; ST_ASC: a number at p.

fsLen:
  push de        ; the token
  call fsArg0    ; Tp, a string
  call fsHlP     ; LD HL,Tp
  pop de
  ld a,e
  ld de,SR_SLN   ; ST_LEN
  cp $C3
  jr z,.lnc
  ld de,SR_ASC   ; ST_ASC

.lnc:
  call fsCall

; Push the number temporary at place
; RGPOS. Main registers but BC change.

fsNum:
  ld a,(RGPOS)   ; k
  or $80         ; a number
  jp fPush

; VAL: LD HL,(Tp+1), LD A,(Tp), LD B,A,
; LD DE,Tp, LD C,0, CALL F32DEC.

fsVal:
  call fsArg0    ; Tp, a string
  ld a,1         ; the parser module
  ld (MODVAL),a
  ld a,(RGPOS)   ; Tp
  call fTAddr
  inc de         ; its address field
  ld a,$2A       ; LD HL,(Tp+1)
  rst $28
  dec de
  ld a,$3A       ; LD A,(Tp)
  rst $28
  rst $18        ; LD B,A: LD DE,Tp
  DB 2,$47,$11
  call wordOut
  rst $18        ; LD C,0
  DB 2,$0E,0
  ld hl,(NOUTVAL)   ; CALL F32DEC
  ld de,DV_DEC
  call callRel
  jr fsNum       ; a number at p

; CHR$: the byte in Tp, LD HL,Tp, CALL
; ST_CHR.

fsChr:
  call fTags     ; the places below p
  call fsHlP     ; LD HL,Tp
  ld de,SR_CHR   ; CALL ST_CHR
  call fsCall
  jp fsPush      ; a string at p

; STRING$: the count in Tp, the
; character in T(p+1), a checked byte
; or a string, then LD HL,Tp, LD
; DE,T(p+1), LD A,0 or 1, CALL ST_STG.

fsStg:
  ld a,(RGPOS)   ; the character's
  inc a          ; entry
  ld hl,RGSTART
  call rgIdx
  ld a,(hl)
  ld c,0         ; a byte: A = 0
  and $C0        ; a number's
  cp $80         ; temporary?
  jr z,.sgb      ; yes
  ld a,(hl)      ; else a string
  push af
  ld a,(RGPOS)   ; at place p + 1
  inc a
  ld (RGPOS),a
  pop af
  call fLeft     ; into T(p+1)
  call fsPush    ; a string
  ld hl,RGPOS    ; back to p
  dec (hl)
  dec (hl)
  ld c,1         ; A = 1

.sgb:
  push bc        ; A's value
  ld hl,RGPOS    ; both places live
  inc (hl)
  inc (hl)
  call fTags
  ld hl,RGPOS    ; back to p
  dec (hl)
  dec (hl)
  call fsHlP     ; LD HL,Tp
  ld a,(RGPOS)   ; LD DE,T(p+1)
  inc a
  call fTAddr
  ld a,$11
  rst $28
  pop bc         ; LD A,0 or 1
  ld a,$3E
  rst $08
  ld a,c
  rst $08
  ld de,SR_STG   ; CALL ST_STG
  call fsCall
  jp fsPush      ; a string at p

%include "STRFUNC.ASM"
