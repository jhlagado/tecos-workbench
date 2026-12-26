;=====================================
;HITSELF: E = proposed head. Z if the
;snake would die, NZ if the square is
;safe. If this step is a grow (E is
;the beetle, and LEN is not already
;64), the tail stays put, so every
;segment is checked. Otherwise the
;tail is leaving and is skipped.
;Keeps DE. Destroys A,B,C,HL
;=====================================
HITSELF:
  LD   A,(LEN)
  PUSH AF          ;Save the real LEN
  LD   C,A
  LD   A,(BEETLE)
  CP   E           ;Moving onto beetle?
  JR   NZ,HS1
  LD   A,C
  CP   BUFSIZE
  JR   NC,HS1      ;Can't grow: skip tail
  JR   HSGO        ;Grow: check all C
HS1:
  DEC  C           ;Tail is leaving
  JR   Z,HSNO      ;Nothing to check
  LD   A,C
HSGO:
  LD   (LEN),A     ;ONSNAKE uses LEN
  CALL ONSNAKE
  POP  BC          ;B = real LEN
  LD   A,B
  LD   (LEN),A     ;Flags from ONSNAKE
  RET
HSNO:
  POP  AF          ;Drop saved LEN
  OR   $01         ;NZ = safe
  RET
;
;=====================================
;ONWALL: E = pos. Z if that square is
;a wall, else NZ. E with bit 7 set
;means off the map (from LEAVE). The
;row byte is at CURMAP+y. Bit 7 is
;column 0, so a mask of $80 is
;shifted right x times.
;Keeps DE. Destroys A,BC,HL
;=====================================
ONWALL:
  LD   A,E
  BIT  7,A         ;Off the 4x4?
  JR   NZ,OWHIT    ;Yes: treat as wall
  CALL POSXY       ;B = x, C = y
  CALL MIDOPEN     ;Open middle dot?
  JR   Z,OWFREE    ;Yes: treat as free
  PUSH BC
  LD   B,0
  LD   HL,(CURMAP)
  ADD  HL,BC       ;HL = map + y
  POP  BC          ;B = x again
  LD   A,(HL)      ;A = row bits
  LD   C,A
  LD   A,$80       ;x = 0 is bit 7
  INC  B
OW1:
  DEC  B
  JR   Z,OW2
  RRCA             ;Mask one column right
  JR   OW1
OW2:
  AND  C           ;That bit set?
  JR   NZ,OWHIT    ;Yes: a wall
OWFREE:
  OR   $01         ;No: NZ = free
  RET
OWHIT:
  XOR  A           ;Z = wall
  RET
;
;ISFREE: E = pos. NZ if a beetle may
;go there: not on the edge of the
;room (row 0 or 7, column 0 or 7,
;where the doorways are), not a wall,
;not a pressure plate, not a dead-end
;pocket, not on the snake. Z if it is
;taken. Keeps DE.
;Destroys A,BC,HL
ISFREE:
  LD   A,E
  CP   8
  JR   C,ISEDGE    ;Row 0
  CP   56
  JR   NC,ISEDGE   ;Row 7
  AND  $07         ;A = column
  JR   Z,ISEDGE    ;Column 0
  CP   7
  JR   Z,ISEDGE    ;Column 7
  CALL ONWALL
  RET  Z           ;Wall: taken
  CALL ONPLATE
  RET  Z           ;A plate
  CALL ISTRAP
  RET  Z           ;Dead-end pocket
  CALL ONSNAKE
  RET              ;Z if on the snake
ISEDGE:
  XOR  A           ;Z = taken
  RET
;
;=====================================
;DIE: lose a life, flash the snake
;red FLASHES times, then restart if
;any lives remain, else GAMEOVER.
;Destroys A,BC,DE,HL,IX
;=====================================
DIE:
  LD   HL,LIVES
  DEC  (HL)        ;One life less
  LD   A,FLASHES
  LD   (FLASHN),A
DIE1:
  CALL DRAWRED     ;Walls + red snake
  CALL WAITFL
  LD   A,(QUIT)
  OR   A
  RET  NZ          ;AD: leave now
  CALL FBCLEAR     ;Snake off; room stays
  CALL DRAWMAP
  CALL DRAWDEC
  CALL DRAWEXIT
  CALL WAITFL
  LD   A,(QUIT)
  OR   A
  RET  NZ
  LD   HL,FLASHN
  DEC  (HL)
  JR   NZ,DIE1
  LD   A,(LIVES)
  OR   A
  JR   Z,GAMEOVER  ;None left
  CALL RESETBTL    ;Every beetle back
  XOR  A
  LD   (CURROM),A  ;Back to room 0
  CALL SETMAP
  CALL INITGAME    ;Fresh length-3 snake
  RET
;
;GAMEOVER: flash the whole room red,
;show GAME OVER and the scores, wait
;for a key, then back to the title.
;Destroys A,BC,DE,HL,IX
GAMEOVER:
  LD   A,FLASHES
  LD   (FLASHN),A
GO1:
  CALL FILLRED     ;Whole room red
  CALL WAITFL
  LD   A,(QUIT)
  OR   A
  RET  NZ
  CALL FBCLEAR
  CALL WAITFL
  LD   A,(QUIT)
  OR   A
  RET  NZ
  LD   HL,FLASHN
  DEC  (HL)
  JR   NZ,GO1
  CALL FBCLEAR
  CALL RGBOFF
  LD   HL,OVERMSG
  CALL SHOWEND     ;LCD: GAME OVER
  CALL WAITKEY
  JP   NEWGAME     ;Same settings
;
;FILLRED: every square in DEADCOL.
;Destroys A,BC,DE,HL
FILLRED:
  LD   C,0         ;C = y
FR1:
  LD   B,0         ;B = x
FR2:
  PUSH BC
  LD   A,DEADCOL
  CALL PLOT
  POP  BC
  INC  B
  LD   A,B
  CP   8
  JR   NZ,FR2
  INC  C
  LD   A,C
  CP   8
  JR   NZ,FR1
  RET
;
;DRAWRED: walls in blue, then every
;segment in DEADCOL. No beetle and no
;white head. Destroys A,BC,DE,HL
DRAWRED:
  CALL FBCLEAR
  CALL DRAWMAP
  CALL DRAWDEC     ;Motifs stay too
  CALL DRAWEXIT    ;Yellow exit stays
  LD   A,(HEADI)
  LD   L,A
  LD   A,(LEN)
  LD   B,A
DRR1:
  PUSH BC
  PUSH HL
  LD   H,RBUF/256
  LD   A,(HL)      ;This segment's room
  LD   C,A
  LD   A,(CURROM)
  CP   C
  JR   NZ,DRR2     ;Other room: skip
  LD   H,BUF/256
  LD   A,(HL)      ;A = segment pos
  CALL POSXY       ;B = x, C = y
  CALL CLRPIX      ;Over a motif
  LD   A,DEADCOL
  CALL PLOT
DRR2:
  POP  HL
  POP  BC
  LD   A,L
  DEC  A           ;Step back one slot...
  AND  BUFMASK     ;...0 wraps to 63
  LD   L,A
  DJNZ DRR1
  CALL SETSEG      ;Lives already down
  RET
;
;WAITFL: hold the current picture for
;FLTIME frames. READKEYS so AD works.
;SHOWSEG keeps the 7-seg lit.
;Destroys A,BC,DE,HL,IX
WAITFL:
  LD   A,FLTIME
  LD   (FRAMES),A
WF1:
  CALL REFRESH
  CALL SHOWSEG
  CALL READKEYS
  LD   A,(QUIT)
  OR   A
  RET  NZ
  LD   HL,FRAMES
  DEC  (HL)
  JR   NZ,WF1
  RET
;
;=====================================
;NEWBTL: put the beetle on a random
;empty cell (not a wall, not on a
;segment in this room). Try RANDOM
;up to TRIES
;times; if every try is taken, walk
;forward cell by cell from the last
;try. No free cell: no beetle.
;Destroys A,BC,DE,HL,IX
;=====================================
NEWBTL:
  LD   A,(LEN)
  CP   BUFSIZE     ;Snake fills board?
  JR   NC,NBTNONE
  LD   D,TRIES     ;D = tries left
NBT1:
  LD   C,RANDOM
  RST  $10         ;A = random
  AND  BUFMASK     ;0-63 = a cell
  LD   E,A         ;E = cell to test
  CALL ISFREE
  JR   NZ,NBTGOT   ;Empty: use it
  DEC  D
  JR   NZ,NBT1     ;Try again
  LD   D,BUFSIZE   ;Safety net: walk
NBT2:
  LD   A,E
  INC  A           ;Next cell...
  AND  BUFMASK     ;...63 wraps to 0
  LD   E,A
  CALL ISFREE
  JR   NZ,NBTGOT
  DEC  D
  JR   NZ,NBT2
NBTNONE:
  LD   A,NOBTL     ;Nowhere to put it
  LD   (BEETLE),A
  RET
NBTGOT:
  LD   A,E
  LD   (BEETLE),A
  RET
;
;ONSNAKE: E = pos. Z set if any of the
;LEN segments is on E in CURROM, else
;NZ. A body square in another room
;does not count. Keeps DE.
;Destroys A,B,C,HL
ONSNAKE:
  LD   A,(HEADI)
  LD   L,A         ;Start at the head
  LD   A,(LEN)
  LD   B,A
ONS1:
  LD   H,BUF/256
  LD   A,(HL)
  CP   E           ;This position?
  JR   NZ,ONS2
  LD   H,RBUF/256
  LD   A,(HL)      ;And this room?
  LD   C,A
  LD   A,(CURROM)
  CP   C
  RET  Z           ;Same pos and room
ONS2:
  LD   A,L
  DEC  A           ;Back one slot
  AND  BUFMASK
  LD   L,A
  DJNZ ONS1
  OR   $01         ;Not found: NZ
  RET
;
;NEXTPOS: A = pos -> A = next pos in
;direction DIR. If the move would
;leave the 8x8 through a doorway,
;change room and appear on the
;opposite edge. Off the tomb: A=$80
;so ONWALL treats it as a wall.
;Destroys BC,HL
NEXTPOS:
  CALL POSXY       ;B = x, C = y
  LD   A,(DIR)
  CP   UP
  JR   NZ,NXP1
  LD   A,C
  OR   A
  JR   Z,LEAVE     ;Top edge
  DEC  C           ;Up: y-1
  JR   XYPOS
NXP1:
  CP   RIGHT
  JR   NZ,NXP2
  LD   A,B
  CP   7
  JR   Z,LEAVE     ;Right edge
  INC  B           ;Right: x+1
  JR   XYPOS
NXP2:
  CP   DOWN
  JR   NZ,NXP3
  LD   A,C
  CP   7
  JR   Z,LEAVE     ;Bottom edge
  INC  C           ;Down: y+1
  JR   XYPOS
NXP3:
  LD   A,B
  OR   A
  JR   Z,LEAVE     ;Left edge
  DEC  B           ;Left: x-1
  JR   XYPOS
;
;LEAVE: if there is a neighbour,
;move there and put B,C on the
;opposite edge. Off the 4x4: return
;A = $80 (a wall). The new head is
;stored with CURROM in RBUF; earlier
;segments keep their own rooms, so
;the body trails back through the
;doorway.
LEAVE:
  PUSH BC          ;Edge x,y
  CALL NXTROM
  JR   C,LVOFF     ;No room that way
  LD   (CURROM),A
  CALL SETMAP
  POP  BC
  LD   A,(DIR)
  CP   UP
  JR   NZ,LV1
  LD   C,7         ;Appear at the bottom
  JR   XYPOS
LV1:
  CP   RIGHT
  JR   NZ,LV2
  LD   B,0         ;Appear on the left
  JR   XYPOS
LV2:
  CP   DOWN
  JR   NZ,LV3
  LD   C,0         ;Appear at the top
  JR   XYPOS
LV3:
  LD   B,7         ;Appear on the right
  JR   XYPOS
LVOFF:
  POP  BC
  LD   A,(DIR)
  CP   RIGHT       ;Exit is on the east
  JR   NZ,LVWALL
  CALL MIDOPEN     ;Leaving the opening?
  JR   NZ,LVWALL
  LD   A,1
  LD   (WON),A     ;Start the ending
  XOR  A
  RET
LVWALL:
  LD   A,$80       ;Off the tomb
  RET
;
;XYPOS: B = x, C = y -> A = y*8 + x
;AND 7 is only a safety net; in-room
;moves already stay in 0-7.
XYPOS:
  LD   A,C
  AND  $07
  RLCA             ;*2
  RLCA             ;*4
  RLCA             ;*8
  LD   C,A
  LD   A,B
  AND  $07
  OR   C           ;A = y*8 + x
  RET
;
;POSXY: A = pos -> B = x, C = y
;Destroys A
POSXY:
  LD   C,A
  AND  $07
  LD   B,A         ;x = low 3 bits
  LD   A,C
  RRCA             ;/2
  RRCA             ;/4
  RRCA             ;/8
  AND  $07
  LD   C,A         ;y = next 3 bits
  RET
;
