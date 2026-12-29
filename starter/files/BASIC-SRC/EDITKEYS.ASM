edPos:
  push af
  ld de,DecBuf
  ld a,(Column)
  call edDigits
  ld a,';'
  ld (de),a
  inc de
  pop af
  call edDigits
  ld a,'H'
  ld (de),a
  inc de
  ld a,'$'
  ld (de),a
  ld de,DecBuf
edEscMsg:
  push de
  ld de,EscSeq
  call edMsg
  pop de
edMsg:
  ld a,(de)
  cp '$'
  ret z
  call pOut
  inc de
  jr edMsg
edDigits:
  ld l,a
  ld h,0
  jp wDec

; Clear the shell echo on F9 return.
edReply:
  call pArrive
edWipe:
  ld de,Clear
  jr edMsg

edQuit:
  call edAsk
edLeave:
  call edWipe
  jp 0

; Open and Quit save on Enter. N skips
; the save. Esc returns to the editor.
edAsk:
  ld a,(Dirty)
  or a
  ret z
  ld de,QuitMsg
  call edPrompt
  call edAnswer
  ret nz
  call impFlush
  call docFile
  jp saveDoc

; Restore the covered row after the
; decision, even if a save fails.
edPrompt:
  push de
  ld a,(Height)
  ld e,0
  call pAtRow
  ld de,Erase
  call edEscMsg
  ld hl,2
  ld (Stale),hl
  pop de
  jr edMsg

; Ignore pending input until Enter is
; released on row 1. Serial has no
; release event.
edAnswer:
  call rawPoll
  or a
  jr nz,edAnswer
  ld a,(3)
  rrca
  jr nc,edRead
  ld a,$FD
  in a,($FE)
  bit 2,a
  jr z,edAnswer
edRead:
  call edKey
  cp 13
  ret z
  cp 27
  jr nz,edSkip
  call edMore
  cp 255
  jr nz,edSeq
  call pCancel
  jp edShow
edSeq:
  cp 'O'
  jr z,edTail
  cp '['
  jr nz,edRead
edTail:
  call edDrain
  jr edRead
edDrain:
  call edMore
  cp '@'
  jr c,edDrain
  ret
edSkip:
  call upper
  cp 'N'
  jr nz,edRead
  or a
  ret

; Up and Down scroll the list of keys.
; Any key but an unused sequence goes
; back. C is the first row shown.
edHelp:
  ld c,0
hpShow:
  push bc
  call edWipe
  ld hl,HelpText
  inc c
  jr hpFirst
hpSkip:
  bit 7,(hl)
  inc hl
  jr z,hpSkip
hpFirst:
  dec c
  jr nz,hpSkip
  ld a,(Height)
  ld b,a
hpRow:
  ld a,(hl)
  inc hl
  push af
  and $7F
  dec a
  ld de,CtrlTxt
  jr nz,hpCh
  call edMsg
  jr hpNext
hpCh:
  inc a
  call pOut
hpNext:
  pop af
  rla
  jr nc,hpRow
  ld a,(hl)
  or a
  jr z,hpKey     ; the last row
  ld de,CrLf
  dec b
  jr z,hpKey
  call edMsg
  jr hpRow

; B is 0 if no row is left below.
hpKey:
  pop bc
  ld b,a
  push bc
  call edKey
  cp 27
  jr nz,hpDone
  call edMore
  cp 255
  jr z,hpDone
hpTail:
  call edDrain
  pop bc
  cp 'A'
  jr z,hpUp
  cp 'B'
  jr nz,hpShow
  ld a,b
  or a
  jr z,hpShow
  inc c
  jr hpShow
hpUp:
  ld a,c
  or a
  jr z,hpShow
  dec c
  jr hpShow
hpDone:
  jp pShow       ; resets the stack

; A row ends at bit 7, up to 19 columns
; wide, and 1 stands for Ctrl+.
HelpText:
  DB "Up/Down Scrol",'l'+$80
  DB "Esc Bac",'k'+$80
  DB "F5 Ru",'n'+$80
  DB "F9 Buil",'d'+$80
  DB 1,"S Sav",'e'+$80
  DB 1,"Shift+S SaveA",'s'+$80
  DB 1,"O Ope",'n'+$80
  DB 1,"F Fin",'d'+$80
  DB 1,"R Replac",'e'+$80
  DB 1,"C Copy line",'s'+$80
  DB 1,"X Cut line",'s'+$80
  DB 1,"V Past",'e'+$80
  DB 1,"P Classic past",'e'+$80
  DB 1,"A Select al",'l'+$80
  DB "Shift+arrows Selec",'t'+$80
  DB "Type over selectio",'n'+$80
  DB "Enter Split lin",'e'+$80
  DB 1,"Up/Down Pag",'e'+$80
  DB 1,"Left/Right En",'d'+$80
  DB "F10/",1,"Q Qui",'t'+$80
  DB 0
CtrlTxt:  DB    "Ctrl+$"

; One in a file being opened names it.
edError:
  ld sp,EdStkTop
  ld a,(Loading)
  push af
  call pCancel
  call pNote
  pop af
  or a
  jr z,edErrKey
  ld a,32
  call pOut
  dec b
  push bc        ; B the room left
  call docInput
  pop bc
  call pNoteCh
edErrKey:
  call pDismiss
  jp edShow

; Each part of the title after the name,
; with its length first.
Header:   DB    3," F1$"
          DB    5," Help$"
          DB    7," F5 Run$"
          DB    9," F9 Build$",0
EscSeq:   DB    27,"[$"
QuitMsg:  DB    "Save? Enter/N/Esc$"
MsgLong:  DB    "Line too long$"
WantCol:  DB    0

MsgMem:   DB    "Out of memory$"
Unfin:    DB    "Unfinished line$"
Dupl:     DB    "Duplicate line$"
NameLong: DB    "Name too long$"
