  or a
  jr z,bzTNew
  ld a,(FKind)
  ld c,a
keyScan:
  dec hl
  dec hl
  ld a,c
  cp (hl)
  dec hl
  jr nz,keyMiss
  ld a,d
  cp (hl)
  jr nz,keyMiss
  dec hl
  ld a,e
  cp (hl)
  jr nz,keyNext
  inc hl
  inc hl
  inc hl
  ld a,(hl)
  ret
keyMiss:
  dec hl
keyNext:
  djnz keyScan
bzTNew:
  ld a,(NSlots)
  cp 255         ; full?
  jp z,noMem
  inc a
  ld (NSlots),a  ; one more used
  dec hl
  dec hl
  dec hl
  dec hl
  ld (MemTop),hl
  push de
  push hl
  ld de,(LResv)
  or a           ; clear borrow
  sbc hl,de      ; still above?
  pop hl
  pop de
  jp c,noMem
  ld (hl),e      ; the first
  inc hl
  ld (hl),d      ; the second
  inc hl
  ld a,(FKind)
  ld (hl),a      ; the kind
  inc hl
  ld de,nNum
  cp 2
  jr nz,ownSlot
  inc de
ownSlot:
  ld a,(de)
  ld (hl),a
  inc a
  ld (de),a
  dec a
  ret
nNum      EQU   LoadTop+11
nStr      EQU   LoadTop+12

; Load errors: print and end.

noNumber:
  ld de,MsgNum
  jp fail        ; print and end

order:
  ld de,MsgOrd
  jp fail        ; print and end

noMem:
  ld de,MsgMem
  jp fail        ; print and end

MsgNum:   DB    "Line number expected"
          DB    13,10,"$"
MsgOrd:   DB    "Line numbers must"
          DB    " ascend",13,10,"$"
MsgMem:   DB    "Out of memory"
          DB    13,10,"$"
DefTab    EQU   LoadTop+13
LastNo    EQU   LoadTop+39
NStart    EQU   LoadTop+43
CvOut     EQU   LoadTop+45
LenPl     EQU   LoadTop+47
FKind     EQU   LoadTop+49
NSlots    EQU   LoadTop+50
MemTop    EQU   LoadTop+51
LResv     EQU   LoadTop+53
