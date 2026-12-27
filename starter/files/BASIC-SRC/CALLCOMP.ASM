; CALL, DEF CALL and REG: BASIC calling
; machine code. DEF CALL gives a name to
; a routine: a ROM service by number, an
; entry of a service in memory found by
; its name, or an address. CALL runs it
; with named registers loaded, and REG
; reads the registers it returned.
;
; A call name has a 3-byte cell, in the
; function namespace with kind 3.
; Running DEF CALL puts a JP to the
; routine in it, so CALL is a CALL of
; the cell. A cell with no JP yet is
; UNDEF'D FUNCTION.
;
; A program that uses any of these gets
; one support block, emitted after its
; code by callsUp. Its layout is below.
; The block's address is fixed in pass
; 1, so code in pass 2 refers to it.
; The routines here emit through emit,
; wordOut, emitW and emits, so IX, IY
; and the alternates may change.

; The support block, by offset:
;
;   0  REGSAVE: keep AF, BC, DE and HL
;   17 ARRADR: HL from an array's block
;      to its first element
;   31 the UNDEF'D FUNCTION hook
;   69 the ILLEGAL QUANTITY hook
;   107 the registers returned, AF (F
;      first), BC, DE and HL
;   115 a word for REG's byte values
;   117 the argument A, then BC, DE, HL

CSREGS    EQU   0
CSARR     EQU   17
CSUF      EQU   31
CSIQ      EQU   69
CRAF      EQU   107
CRBC      EQU   109
CRDE      EQU   111
CRHL      EQU   113
CTA       EQU   117
CTBC      EQU   118
CTDE      EQU   120
CTHL      EQU   122
CSLEN     EQU   124

; Compile DEF CALL name=form, with HL
; after DEF and A the CALL token. The
; form is ROM n, a ROM service 0 to
; 255; "NAME",version,entry, entry
; number entry, from 0, of the service
; NAME of that version or later; or an
; expression, an address. A missing
; service is UNDEF'D FUNCTION when the
; DEF runs. Other forms are SYNTAX.
; Jumps on to the next statement. Main
; registers change.

tryDCall:
  inc hl         ; past CALL
  call cName     ; the name's cell
  call expect    ; the = token
  DB $B2
  rst $20
  cp $DA         ; ROM
  jr z,dcRom
  cp 34          ; a service's name
  jr z,dcName

; An address: its value goes in the
; cell's word, then the JP.

  call fXpr      ; DE = the value
  push hl        ; the source cursor
  call selCv     ; for F32ADR
  call ldHlw        ; LD HL,slot
  ld de,(CLCELL)
  inc de         ; the cell's word
  call ldDew     ; LD DE,cell+1
  call cladr     ; CALL F32ADR
  call dcjp      ; then the JP
  call xpEmpty   ; reset the slot top
  jr dcEnd

; ROM n: a stub LD C,n and JP TEC_SVC
; follows, jumped over. The cell jumps
; to the stub.

dcRom:
  inc hl         ; past ROM
  call cNum      ; E = n, 0 to 255
  ld (CLNUM),a
  push hl        ; the source cursor
  ld a,17
  call posFwd    ; the stub follows
  call ldHlw        ; LD HL,stub
  ld de,(CLCELL)
  inc de         ; the cell's word
  ld a,$22       ; LD (cell+1),HL
  rst $28
  call dcjp      ; the cell's JP
  ld a,8         ; past the JP and
  call posFwd    ; the 5-byte stub
  ld a,$C3       ; JP past the stub
  rst $28
  ld a,$0E       ; LD C,n
  rst $08
  ld a,(CLNUM)
  rst $08
  ld a,$C3       ; JP TEC_SVC
  ld de,$BF40
  rst $28

dcEnd:
  pop hl         ; the source cursor
  call spendSt   ; nothing may follow
  jp nz,synErr
  jp nextStmt

; "NAME",version,entry: TNFIND, ROM
; service 13, finds the record by its
; 8-byte name, padded with spaces, and
; returns its entry table. The cell
; jumps to the entry's address in it.
; The name follows the code, which
; jumps over it.

dcName:
  call qLit      ; the name, 1 to 8
  ld a,(LITLEN)
  dec a          ; 0 to 7 is fine
  cp 8
  jp nc,synErr
  call expect
  DB ','
  call cNum      ; the least version
  ld (CLNUM),a
  call expect
  DB ','
  call cNum      ; the entry number
  cp 128         ; 0 to 127
  jp nc,synErr
  ld (CLENT),a
  push hl        ; the source cursor
  ld a,35
  call posFwd    ; the name follows
  call ldDew     ; LD DE,name
  ld a,$06       ; LD B,version
  rst $08
  ld a,(CLNUM)
  rst $08

; LD C,13 then CALL TEC_SVC: TNFIND.

  rst $18        ; LD C,13: CALL BF40h
  DB 5,$0E,13,$CD,$40,$BF
  ld c,CSUF      ; carry: none found
  ld a,$DA       ; JP C,the hook
  call csemw
  ld a,(CLENT)
  add a,a        ; its word's offset
  ld e,a
  ld d,0
  call ldDew     ; LD DE,offset

; ADD HL,DE, then the word there into
; HL: LD E,(HL), INC HL, LD D,(HL) and
; EX DE,HL.

  rst $18
  DB 5,$19,$5E,$23,$56,$EB
  ld de,(CLCELL)
  inc de         ; the cell's word
  ld a,$22       ; LD (cell+1),HL
  rst $28
  call dcjp      ; the cell's JP
  ld a,11        ; past the JP and
  call posFwd    ; the 8-byte name
  ld a,$C3       ; JP past the name
  rst $28

; The name's bytes, then spaces to
; eight.

  ld hl,(LITPTR)
  ld a,(LITLEN)
  ld b,a         ; its length
  call emitHb
  ld a,(LITLEN)
  sub 8          ; A = minus the pad
  jp z,dcEnd     ; eight: none
  ld b,a

dcPad:
  ld a,' '       ; a padding space
  rst $08
  inc b          ; up to eight
  jr nz,dcPad
  jp dcEnd

; Emit LD A,C3h then LD (cell),A: the
; cell's JP, and the same C3h into
; context byte 19, the mark that DEF
; CALL ran. A and DE change.

dcjp:
  rst $18        ; LD A,C3h
  DB 2,$3E,$C3
  ld de,(CLCELL)
  ld a,$32       ; LD (cell),A
  rst $28

; LD (context byte 19),A: the program
; may claim the display now, so a fatal
; error gives it back before printing.

  ld a,$32
  ld de,RT_COL+1
  jp emitRt

; Compile CALL name with HL after CALL.
; Each argument, after a comma, sets a
; register: A, B, C, D, E, H or L to a
; byte, BC, DE or HL to a word. A word
; register also takes the address of a
; string's bytes, S$, or of an integer
; or f32 array's first element, T%().
; Other registers are undefined. The
; code checks the cell, loads the
; registers, calls the routine and
; keeps what it returns for REG. Jumps
; on to the next statement. Main
; registers change.

tryCall:
  call cName     ; the name's cell
  xor a          ; nothing set yet
  ld (CLMASK),a
  ld (CLNADR),a

clLoop:
  call spendSt   ; the statement's end?
  jp z,clEmit
  call expect    ; then an argument
  DB ','
  rst $20
  call clReg     ; its register
  ld a,(CLRKND)
  or a           ; a byte register?
  jr z,clExpr
  rst $20
  push hl        ; the value's start
  call nameKey   ; a name?
  jr c,clNotA
  ld (CLANAME),de
  cp 2           ; a string?
  jr nz,clArr
  call spendSt   ; S$ alone, at the
  jr z,clStr     ; statement's end
  cp ','         ; or before a comma
  jr nz,clNotA

clStr:
  pop de         ; drop the start
  ld a,2
  ld de,(CLANAME)
  call vCell     ; DE = its descriptor
  xor a          ; a string's bytes
  jr clAddr

; T%() or T(): an array's elements.

clArr:
  ld (CLAKIND),a
  ld a,(hl)
  cp '('         ; a bracket next?
  jr nz,clNotA
  inc hl         ; past the bracket
  rst $20
  cp ')'         ; nothing inside?
  jr nz,clNotA
  inc hl         ; past it
  pop de         ; drop the start
  ld a,(CLAKIND)
  ld de,(CLANAME)
  call aCell     ; DE = its cell
  ld a,1         ; an array's elements

; Record an address argument: kind A,
; cell DE, for the register just read.
; Its value is loaded just before the
; call, after every other argument, so
; nothing can move it.

clAddr:
  push hl        ; the source cursor
  push de        ; the cell
  ld hl,CLNADR
  ld e,a         ; the kind
  ld a,(hl)
  cp 3           ; room for three
  jp nc,synErr
  ld a,e
  ld e,(hl)      ; entries so far
  inc (hl)       ; one more
  ld d,0
  ld hl,CLATAB   ; the entry's place:
  add hl,de      ; four bytes each
  add hl,de
  add hl,de
  add hl,de
  ld (hl),a      ; the kind
  inc hl
  ld a,(CLROFF)
  ld (hl),a      ; the register's word
  inc hl
  pop de
  ld (hl),e      ; the cell
  inc hl
  ld (hl),d
  pop hl         ; the source cursor
  jr clLoop

clNotA:
  pop hl         ; back to its start

; An argument by pArg: a word in HL,
; LD (word),HL, or a byte in A, LD
; (byte),A.

clExpr:
  rst $20        ; its start
  ld (XPSOURCE),hl
  ld a,(CLRKND)
  or a           ; a byte?
  ld a,9
  jr z,clxKind
  dec a          ; a word, 8

clxKind:
  call pArg      ; compiled
  push hl        ; the source cursor
  ld a,(CLRKND)
  or a           ; a word?
  ld a,$22       ; LD (word),HL
  jr nz,clcPut
  ld a,$32       ; LD (byte),A

clcPut:
  push af        ; the store's opcode
  ld a,(CLROFF)
  ld c,a         ; the argument's place
  pop af

clStore:
  call csemw
  pop hl
  jp clLoop

; Emit the call itself.

clEmit:
  push hl        ; the source cursor
  ld de,(CLCELL)
  ld a,$3A       ; LD A,(cell)
  rst $28
  rst $18        ; CP C3h: a JP there?
  DB 2,$FE,$C3
  ld c,CSUF      ; else UNDEF'D
  ld a,$C2       ; JP NZ,the hook
  call csemw

; The address arguments, in order.

  ld hl,CLATAB
  ld a,(CLNADR)
  or a           ; any?
  jr z,clLoads
  ld b,a

claLoop:
  push bc        ; entries left
  ld a,(hl)      ; the kind
  inc hl
  ld c,(hl)      ; the register's word
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)      ; the cell
  inc hl
  push hl        ; the next entry
  push bc        ; the word
  or a           ; a string?
  jr nz,claArr
  inc de         ; its bytes' pointer
  ld a,$2A       ; LD HL,(pointer)
  rst $28
  jr cLastO

claArr:
  ld a,$2A       ; LD HL,(cell)
  rst $28
  ld c,CSARR     ; HL to its elements
  ld a,$CD       ; CALL ARRADR
  call csemw

cLastO:
  pop bc         ; C = the word
  ld a,$22       ; LD (word),HL
  call csemw
  pop hl         ; the next entry
  pop bc
  djnz claLoop

; The registers set, from their words:
; mask bit 0 A, 1 BC, 2 DE and 3 HL.

clLoads:
  ld a,(CLMASK)
  rra            ; A set?
  push af
  ld c,CTA
  ld a,$3A       ; LD A,(argument A)
  call c,csemw
  pop af
  rra            ; B or C set?
  push af
  ld c,CTBC      ; LD BC,(argument BC)
  ld a,$4B
  call c,csemed
  pop af
  rra            ; D or E set?
  push af
  ld c,CTDE      ; LD DE,(argument DE)
  ld a,$5B
  call c,csemed
  pop af
  rra            ; H or L set?
  ld c,CTHL
  ld a,$2A       ; LD HL,(argument HL)
  call c,csemw
  ld de,(CLCELL)
  ld a,$CD       ; CALL the cell
  rst $28
  ld c,CSREGS    ; then keep the result
  ld a,$CD       ; CALL REGSAVE
  call csemw
  pop hl         ; the source cursor
  jp nextStmt

%include "CALLARG.ASM"
