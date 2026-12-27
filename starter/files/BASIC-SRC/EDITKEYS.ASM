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
  ld de,EscSeq
  call edMsg
  ld de,DecBuf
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

edQuit:
  call edAsk
edLeave:
  ld de,Clear
  call edMsg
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
  call edMsg
  ld hl,2
  ld (Stale),hl
  pop de
  jp edMsg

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
  jp z,edShow
  cp 'O'
  jr z,edTail
  cp '['
  jr nz,edRead
edTail:
  call edMore
  cp '@'
  jr c,edTail
  jr edRead
edSkip:
  call upper
  cp 'N'
  jr nz,edRead
  or a
  ret

edHelp:
  ld de,Clear
  call edMsg
  ld de,HelpText
  call edMsg
  call pDismiss
  jp pShow

HelpText: DB    "F5 Run F9 Build",13,10
          DB    "^F Find ^R Replace"
          DB    13,10,"^O Open ^S Save"
          DB    13,10,"^Q/F10 Quit Esc Out"
          DB    "$"

edError:
  call pCancel
  ld sp,EdStkTop
  call pNote
  call pDismiss
  jp edShow

Header:   DB    " F5 Run F9 Build ^Q$"
EscSeq:   DB    27,"[$"
QuitMsg:  DB    "Save? Enter/N/Esc$"
MsgLong:  DB    "Line too long$"
WantCol:  DB    0

MsgMem:   DB    "Out of memory$"
Unfin:    DB    "Unfinished line$"
Dupl:     DB    "Duplicate label$"
