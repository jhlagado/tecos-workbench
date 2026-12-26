XpPTab:
  DB $5C,122     ; \
  DB $DD,121     ; MOD
  DB $DC,60      ; XOR
  DB $D0,125     ; unary minus
  DB $E0,100     ; relations
  DB $A8,90      ; NOT
  DB $AE,127     ; ^
  DB 175,80      ; AND, AFh
  DB $B0,70      ; OR
  DB $AC,123     ; *
  DB $AD,123     ; /
XPPTABN   EQU   ($-XpPTab)/2

; The parser's state, 11 bytes, just
; after its code: XpCEnd marks where the
; code ends. With XPOPS the parse uses
; 267 bytes.

XpCEnd:
XpInput:
  DW 0           ; the next byte
XpLeft:
  DB 0           ; bytes left in span
XpWant:
  DB 0           ; 1: a value is due
XpDepth:
  DB 0           ; values held
XpCount:
  DW 0           ; stack entries
XpOp:
  DB 0           ; the incoming one
XpPrior:
  DB 0           ; its priority
XpRel:
  DB 0           ; relation signs seen

; STR$ goes to xpAtom first, which
; takes STR$(V%) of an integer as one
; value. Status 6 declines it, and it
; is a string function as before.

xpStrAt:
  ld hl,(XpInput)
  ld a,(XpLeft)  ; the bytes left
  ld b,a
  call xpAtom    ; STR$(V%)?
  cp 6           ; declined?
  jp nz,xpAtRes  ; no: its status
  ld a,$C4       ; STR$ as a function
  jp xpSfunc
