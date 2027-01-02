FindMsg:  DB    "Find: "

; Go to what Ctrl+F's text names. Carry
; and A E_LINE if nothing. A word that
; is not a name is not in the table.

fdRun:
  ld a,(EdLen)
  or a
  jp z,fdBad
  ld a,(LcdMem+5)
%IF Tbug
  ld hl,VdMark
  cp (hl)
%ELSE
  cp SELMARK
%ENDIF
  jp z,fdRunPic
  call fdHex
  jp nz,fdRunNam
  jp pcFind

; Z for next, NZ for previous: the
; next or the previous line with FdId's
; name, else past the end, saying so.
; Carry and A E_LINE if none.

fdStep:
  ld hl,(VwSel)
  jr z,.next
  call fdPrev
  jp nz,fdGo
  ld hl,(PjLines)
  call fdPrev
  jr .wrap

.next:
  inc hl
  call fdTail
  jp nz,fdGo
  call fdAll     ; wrap from top, Z

.wrap:
  jp z,fdBad
  call fdGo
  ld hl,WrapMsg
  jp msgStr

; Previous scans the nearest band first.
; Round down after taking a full 256
; lines, so long searches restart on X02
; record boundaries.

fdPrev:
  ld d,h
  ld e,l
  ld l,0
  ld a,h
  or a
  jr z,.test
  dec h

.test:
  inc a          ; previous, NC NZ
  push hl
  call fdWalk
  pop de
  ret nz
  ex de,hl       ; earlier band ends
  ld a,h         ; where this began
  or a
  jr nz,fdPrev
  ret

fdAll:
  ld hl,0

fdTail:
  ld de,(PjLines)

; Search [HL, DE). Carry for Find,
; NC and Z for first, NC and NZ for
; last. Return HL, Z if no match.

fdWalk:
  push af
  ld (LsGoal),de
  call lsSeek    ; clamp past EOF
  ld bc,(LsLine)
  ld hl,NONE
  ld (FdFirst),hl

.line:
  ld hl,(LsGoal)
  or a
  sbc hl,bc
  jr z,.end
  ld h,b
  ld l,c
  call lnAt
  push bc
  inc hl
  ld a,(hl)
  and 15
  ld b,a         ; fields remaining
  inc hl
  ld de,(FdId)
  ld c,0
  ld a,(hl)
  cp e
  inc hl
  jr nz,.refs
  ld a,(hl)
  cp d
  jr nz,.refs
  ld c,3         ; defines

.refs:
  ld a,b
  or a
  jr z,.mark

.ref:
  ld a,b
  dec a
  add a,a
  add a,a
  add a,a
  ld hl,rowData+6
  call plusA
  bit 0,(hl)     ; skip numeric data
  jr nz,.next
  inc hl
  inc hl
  ld a,(hl)
  cp e
  jr nz,.next
  inc hl
  ld a,(hl)
  cp d
  jr nz,.next
  set 0,c        ; uses

.next:
  djnz .ref

.mark:
  pop hl         ; line number
  ld a,c
  or a
  jr z,.past
  pop af
  push af
  jr c,.def
  jr z,.found
  jr .keep

.def:
  bit 1,c
  jr nz,.found
  ld a,(FdFirst+1)
  inc a          ; lines below 2000h
  jr nz,.past

.keep:
  ld (FdFirst),hl

.past:
  inc hl
  ld b,h
  ld c,l
  jr .line

.end:
  ld hl,(FdFirst)

.found:
  pop af
  jp fdNone

; Parse the query once per draw or
; acceptance. NZ for names or overflow.

fdHex:
  call fdText
  call hexAll
  ret nz
  ld ix,Val1
  call vZero
  call hexRun
  ld a,(Val1+2)
  or a
  ret

; Bring the table to the query. Carry
; when a key ends the search. Another
; letter drops matches and reads on. A
; shorter query starts again.

ftFill:
  ld hl,FtLen
  ld a,(EdLen)
  ld b,(hl)
  ld (hl),a
  sub b
  jp z,ftRead
  jr c,ftClear
  inc hl
  ld a,(hl)      ; FtKeep
  inc a
  jr z,ftClear   ; some left out
  dec a
  jr nz,.keep
  ld a,5         ; read them again

.keep:
  dec a
  ld (hl),a
  ld hl,FtTab
  ld d,h
  ld e,l

.entry:
  call ftAtEnd
  jr z,.end
  push hl
  push de
  call ftTest
  pop de
  pop hl
  ld bc,8
  jr nz,.drop
  ldir           ; leaves BC zero

.drop:
  add hl,bc
  jr .entry

.end:
  ld (FtEnd),de
  jp ftRead

; Read from the first slot, for rows
; above DE after BC matches.

ftClear:
  ld de,0
  ld b,d
  ld c,d

ftOver:
  ld (FtLow),de
  ld (FtBase),bc
  ld hl,FtTab
  ld (FtEnd),hl
  ld hl,0
  ld (FtPos),hl
  ld a,4
  ld (FtKeep),a
  jp ftRead

; Prompt below three results. The
; selected row is always at the top.

fdList:
%IF Tbug
  ld a,(VdProm)
  ld (VwCurR),a
  call lcdRow
  ex de,hl
%ENDIF
  ld hl,FindMsg
%IF Tbug == 0
  ld de,LcdMem+60
%ENDIF
  ld bc,6
  ldir
%IF Tbug == 0
  ld a,3
  ld (VwCurR),a
%ENDIF
  ld a,(EdLen)
  or a
  jr nz,.text
  dec a
  ld (FtLen),a   ; no table yet
  ret

.text:
  ld c,a
  ld hl,EdBuf
  ldir
  ld a,'_'
  ld (de),a
  ld hl,(FdSkip)
  push hl
  call fdHex
  jr nz,.names
  pop de
  ld a,d
  or e
  jr nz,.skip
  push de
  ld de,LcdMem+1
  call lcdW
%IF Tbug
  ld a,(VdMark)
%ELSE
  ld a,SELMARK
%ENDIF
  ld (LcdMem),a
  ld hl,VwR
  inc (hl)
  jr .names

.skip:
  dec de
  push de

.names:
  ld a,(EdBuf)
  cp 'A'
%IF Tbug
  jp c,.done
%ELSE
  jr c,.done
%ENDIF
  call ftFill

.at:
%IF Tbug
  jp c,.done     ; a key came
%ELSE
  jr c,.done     ; a key came
%ENDIF
  pop hl
  push hl        ; matches to pass
  ld de,(FtBase)
  or a
  sbc hl,de
  jr c,.first
  add hl,hl
  add hl,hl
  add hl,hl
  ld de,FtTab
  add hl,de
  ld a,(FtKeep)
  inc a
  jr nz,.draw    ; every match is here
  push hl
%IF Tbug
  ld a,(VdProm)
  add a,a
  add a,a
  add a,a
  ld e,a
  ld d,0
%ELSE
  ld de,3*8
%ENDIF
  add hl,de
  ex de,hl
  ld hl,(FtEnd)
  or a
  sbc hl,de
  pop hl
  jr nc,.draw

; Too many matches for one table. Read
; again from the selected one.

  ld de,-8
  add hl,de
  ld e,(hl)
  inc hl
  ld d,(hl)      ; the row before it
  pop bc
  push bc
  call ftOver
  jr .at

.first:
  call ftClear
  jr .at

.draw:
  call ftAtEnd
  jr nc,.done
  push hl
  inc hl
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  push de        ; slot
  ld hl,VwR
  ld a,(hl)
  inc (hl)
  call lcdRow
  or a
  jr nz,.addr
%IF Tbug
  ld a,(VdMark)
%ELSE
  ld a,SELMARK
%ENDIF
  ld (LcdMem+5),a

.addr:
  inc hl
  ex de,hl
  pop hl
  push hl
  push de
  call vtGet
  ex de,hl
  pop de
  call lcdW
  inc de
  pop hl
  call symAt     ; keeps DE
  ld bc,8
  ldir
  pop hl
  ld c,8
  add hl,bc
%IF Tbug
  ld a,(VdProm)
  ld e,a
%ENDIF
  ld a,(VwR)
%IF Tbug
  cp e
%ELSE
  cp 3
%ENDIF
  jr c,.draw

.done:
  pop hl
  ret

; The notes for Edit's own work.

loadNote:
%IF Tbug
  call vdInit
%ENDIF
  ld hl,LoadRow
  call showNote
  jp coRead

showNote:
%IF Tbug
  jp noteOut
%ELSE
  ld bc,$0302
  jp TEC_SVC
%ENDIF
LoadRow:  DB    "Loading...          "

; The names file is read once, in its
; own order. FtTab keeps the matches in
; source order, the first FTMAX: the row
; of the definition plus one, the slot
; and the next four characters. Nothing
; else in the bank may follow FtLen. The
; build checks that. A fresh copy of the
; bank has FFh at FtLen, longer than a
; query, so the names are read again.
; The bytes after it are not in the
; file.

%IF Tbug
FTMAX     EQU   82
%ELSE
FTMAX     EQU   135
%ENDIF

; its query letters kept next slot

FtLen:    DB    255
FtKeep    EQU   FtLen+1
FtPos     EQU   FtKeep+1
FtEnd     EQU   FtPos+2

; rows before and matches

FtLow     EQU   FtEnd+2
FtBase    EQU   FtLow+2
%IF Tbug
FtTab     EQU   VdEnd
%ELSE
FtTab     EQU   FtBase+2
%ENDIF
FtLim     EQU   FtTab+FTMAX*8
