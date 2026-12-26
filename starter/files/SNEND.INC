;=====================================
FILSCR:
  PUSH DE
  LD   DE,SCRTXT
  LD   BC,21
  LDIR             ;Copy the line
  POP  HL          ;HL = the number
  LD   DE,SCRTXT+13
  LD   C,0         ;0 = still leading
  LD   B,2
FS2:
  LD   A,(HL)
  RRCA
  RRCA
  RRCA
  RRCA
  CALL FSONE
  LD   A,(HL)
  CALL FSONE
  INC  HL
  DJNZ FS2
  LD   A,C
  OR   A
  RET  NZ          ;Any digit?
  LD   A,'0'
  LD   (SCRTXT+16),A
  RET
;
FSONE:
  AND  $0F
  JR   NZ,FSDIG
  LD   A,C
  OR   A
  JR   NZ,FSZ
  LD   A,' '       ;Leading blank
  LD   (DE),A
  INC  DE
  RET
FSZ:
  XOR  A
FSDIG:
  ADD  A,'0'
  LD   (DE),A
  INC  DE
  LD   C,1
  RET
;
;WAITKEY: 7-seg stays lit, matrix
;is already dark. Any new key, AD
;too, returns (to the title).
;Destroys A,BC,DE
;=====================================
WAITKEY:
  CALL SHOWSEG
  LD   C,SCANKEYS
  RST  $10
  JR   NC,WAITKEY  ;No new key
  RET              ;Back to the title
;
;ANFRM: one ending frame.
;Destroys A,BC,DE,HL
;=====================================
ANFRM:
  CALL REFRESH
  CALL SHOWSEG
  CALL READKEYS
  RET
;
;ANWAIT: B = number of ANFRM.
;Stops early if QUIT is set.
;Destroys A,BC,DE,HL
;=====================================
ANWAIT:
  PUSH BC
  CALL ANFRM
  POP  BC
  LD   A,(QUIT)
  OR   A
  RET  NZ
  DJNZ ANWAIT
  RET
;
;FADFRM: one PWM frame. If the
;low 3 bits of the counter are
;less than FADE, light the matrix;
;otherwise leave it dark for about
;the same time. Destroys A,BC,DE,HL
;=====================================
FADFRM:
  LD   HL,ANCNT
  INC  (HL)
  LD   A,(HL)
  AND  7
  LD   C,A
  LD   A,(FADE)
  CP   C           ;Duty > count?
  JR   Z,FDOFF
  JR   C,FDOFF
  CALL ANFRM
  RET
FDOFF:
  CALL RGBOFF
  LD   D,8         ;Match one REFRESH
FD1:
  LD   B,ONTIME
  DJNZ $
  DEC  D
  JR   NZ,FD1
  CALL SHOWSEG
  CALL READKEYS
  RET
;
;ENDRUN: the ending. A long snake
;of SNLEN segments zig-zags up the
;2-wide corridor. The bars stay
;still until the head is on row 2,
;then the camera pans up with it:
;the bars, then the black edge, the
;sand and the sky scroll down. On
;the sand the snake turns right,
;still zig-zagging, and goes on
;until its tail is off the screen.
;Destroys A,BC,DE,HL
;=====================================
ENDRUN:
  LD   A,ENDTOP
  LD   (SCRY),A    ;Corridor only
  LD   HL,ENDX
  LD   B,SNLEN
  LD   A,3
  CALL FILLB       ;All x = 3
  LD   HL,ENDW
  LD   B,SNLEN
  LD   A,ENDSTW
  CALL FILLB       ;All below the screen
ENR1:
  CALL ENSTEP      ;Move one step
  CALL DRAWEND
  LD   B,ENDDLY
  CALL ANWAIT
  LD   A,(QUIT)
  OR   A
  RET  NZ
  LD   A,(ENDX+SNLEN-1)
  CP   8           ;Tail off the right?
  JR   C,ENR1
  LD   B,ENDHOLD
  CALL ANWAIT      ;Hold the empty scene
  RET
;
;ENSTEP: every segment moves up to
;the place of the one in front (the
;tables ENDX and ENDW, head first),
;then the head moves on. In the
;corridor (row 4 or more) it goes up
;one row, to column 3 on an even
;row and 4 on an odd row. On the
;sand (rows 2-3) it goes one column
;right and swaps rows. The camera
;keeps the head on screen row 2 and
;only ever goes up.
;Destroys A,BC,DE,HL
;=====================================
ENSTEP:
  LD   HL,ENDX+SNLEN-2
  LD   DE,ENDX+SNLEN-1
  LD   BC,SNLEN-1
  LDDR             ;Body x follows
  LD   HL,ENDW+SNLEN-2
  LD   DE,ENDW+SNLEN-1
  LD   BC,SNLEN-1
  LDDR             ;Body rows follow
  LD   A,(ENDW)    ;Head row
  CP   4
  JR   C,ENS1      ;On the sand
  DEC  A           ;Up one row
  LD   (ENDW),A
  AND  1
  ADD  A,3         ;Even 3, odd 4
  LD   (ENDX),A
  JR   ENS2
ENS1:
  XOR  1           ;Row 2 <-> row 3
  LD   (ENDW),A
  LD   HL,ENDX
  INC  (HL)        ;One column right
ENS2:
  LD   A,(ENDW)
  SUB  2           ;Head on screen row 2
  LD   HL,SCRY
  CP   (HL)
  RET  NC          ;Camera only goes up
  LD   (HL),A
  RET
;
;DRAWEND: the 8 rows of the world
;from row SCRY down, then the snake,
;tail first so the head is on top.
;A segment off the screen (below
;it, or right of column 7) is not
;drawn. Destroys A,BC,DE,HL
;=====================================
DRAWEND:
  CALL FBCLEAR
  LD   C,0         ;C = screen row
DRE1:
  LD   A,(SCRY)
  ADD  A,C         ;A = world row
  CP   2
  JR   C,DRESKY    ;Rows 0-1
  CP   4
  JR   C,DRESND    ;Rows 2-3
  JR   Z,DRENXT    ;Row 4: black edge
  AND  1
  LD   A,EXITCOL   ;Even: yellow
  JR   Z,DRECOR
  LD   A,WALLCOL   ;Odd: blue
DRECOR:
  LD   E,$E7       ;Walls, gap at 3-4
  JR   DREFIL
DRESKY:
  LD   A,SKYCOL
  LD   E,$FF       ;Whole row
  JR   DREFIL
DRESND:
  LD   A,SANDCOL
  LD   E,$FF
DREFIL:
  CALL FILROW
DRENXT:
  INC  C
  LD   A,C
  CP   8
  JR   NZ,DRE1
  LD   HL,ENDX+SNLEN-1
  LD   B,SNLEN     ;Tail first
DRS1:
  PUSH BC
  PUSH HL
  LD   A,(HL)      ;A = x
  CP   8
  JR   NC,DRS3     ;Off the right
  LD   D,A
  LD   A,L
  ADD  A,ENDW-ENDX
  LD   L,A         ;Same slot in ENDW
  LD   A,(SCRY)
  LD   E,A
  LD   A,(HL)      ;A = world row
  SUB  E           ;A = screen row
  CP   8
  JR   NC,DRS3     ;Below the screen
  LD   C,A
  LD   A,B         ;B = 1: the head
  LD   B,D         ;B = x, C = y
  CP   1
  LD   A,BODYCOL
  JR   NZ,DRS2
  LD   A,HEADCOL
DRS2:
  PUSH AF
  CALL CLRPIX      ;Over sand or bars
  POP  AF
  CALL PLOT
DRS3:
  POP  HL
  POP  BC
  DEC  HL
  DJNZ DRS1
  RET
;
;FILROW: C = row, A = colour,
;E = column mask (bit 7 = left).
;Lights those pixels in that colour.
;Keeps BC,DE. Destroys A,HL
;=====================================
FILROW:
  PUSH BC
  LD   B,A         ;B = colour bits
  LD   A,C
  AND  $07
  LD   L,A
  LD   H,FB/256    ;HL = red byte, row y
  LD   C,3         ;Red, green, blue
FRW1:
  RR   B           ;Next colour bit
  JR   NC,FRW2
  LD   A,(HL)
  OR   E           ;Light the mask
  LD   (HL),A
FRW2:
  LD   A,L
  ADD  A,8         ;Next plane
  LD   L,A
  DEC  C
  JR   NZ,FRW1
  POP  BC
  RET
;
;ENDFAD: dim the last outside
;picture to black, lighting it on
;fewer frames each step (PWM).
;Destroys A,BC,DE,HL
;=====================================
ENDFAD:
  LD   A,FADEMAX
  LD   (FADE),A
  XOR  A
  LD   (ANCNT),A
EFD1:
  LD   B,FADSTEP
EFD2:
  PUSH BC
  CALL FADFRM
  POP  BC
  LD   A,(QUIT)
  OR   A
  RET  NZ
  DJNZ EFD2
  LD   HL,FADE
  LD   A,(HL)
  OR   A
  RET  Z
  DEC  (HL)
  JR   EFD1
;
;=====================================
;DOORANI: the exit has just opened.
;The game stops: the snake is drawn
;and held still for DOORWT frames.
;Then the 8x8 shows a
;yellow and blue striped door; its
;middle 4 columns rise one row at a
;time, leaving black from the bottom
;up, with a scraping sound. Then
;UPDATE returns and the main loop
;draws the room again. FRAMES is
;not used here, so the next step
;still waits a full STEPS.
;Destroys A,BC,DE,HL,IX
;=====================================
DOORANI:
  CALL DRAW        ;Snake on the beetle
  LD   B,DOORWT
  CALL ANWAIT      ;Frozen for a moment
  LD   A,(QUIT)
  OR   A
  RET  NZ          ;AD: leave now
  LD   A,$5A
  LD   (NOISE),A   ;Any non-zero seed
  XOR  A
  LD   (SCRY),A    ;Door raised 0 rows
DOR1:
  CALL DRAWDR
  LD   B,DOORSTP
DOR2:
  PUSH BC
  CALL ANFRM       ;Show it, keys, 7-seg
  CALL SCRAPE      ;Noise burst
  POP  BC
  LD   A,(QUIT)
  OR   A
  RET  NZ          ;AD: leave now
  DJNZ DOR2
  LD   HL,SCRY
  INC  (HL)        ;Raise one more row
  LD   A,(HL)
  CP   9           ;0 to 8 rows up
  JR   C,DOR1
  RET
;
;DRAWDR: the door frame, columns
;0-1 and 6-7, is still yellow and
;blue stripes. The door, columns
;2-5, shows its row SCRY+y, or black
;if that is past its bottom row.
;Destroys A,BC,DE,HL
;=====================================
DRAWDR:
  CALL FBCLEAR
  LD   C,0         ;C = screen row
DRD1:
  LD   A,C
  AND  1
  LD   A,EXITCOL   ;Even: yellow
  JR   Z,DRD2
  LD   A,WALLCOL   ;Odd: blue
DRD2:
  LD   E,$C3       ;The frame
  CALL FILROW
  LD   A,(SCRY)
  ADD  A,C         ;Door row seen here
  CP   8
  JR   NC,DRD4     ;Door gone: black
  AND  1
  LD   A,EXITCOL
  JR   Z,DRD3
  LD   A,WALLCOL
DRD3:
  LD   E,$3C       ;The door
  CALL FILROW
DRD4:
  INC  C
  LD   A,C
  CP   8
  JR   NZ,DRD1
  RET
;
;SCRAPE: SCRHALF speaker toggles,
;each half a random length from an
;8-bit shift register in NOISE, so
;it sounds rough, not like a note.
;Silent if SCRHALF is 0.
;Destroys A,BC,D
;=====================================
SCRAPE:
  LD   A,SCRHALF
  OR   A
  RET  Z           ;0 = no sound
  LD   C,A         ;C = half-cycles
  XOR  A
SCR1:
  XOR  SPKBIT
  OUT  (DIGITP),A  ;Toggle the speaker
  LD   D,A         ;Keep the port value
  LD   A,(NOISE)
  ADD  A,A         ;Shift left
  JR   NC,SCR2
  XOR  $1D         ;Feed back
SCR2:
  LD   (NOISE),A
  AND  $3F
  OR   $40         ;Delay 64 to 127
  LD   B,A
  DJNZ $
  LD   A,D
  DEC  C
  JR   NZ,SCR1
  XOR  A
  OUT  (DIGITP),A  ;Speaker off
  RET
;
;=====================================
;AWARD: DE = points earned. Adds the
;speed bonus, then ADDSCORE. SPDSEL
;is 0, 1 or 2, so the bonus is
;DE * SPDSEL / 4, rounded down:
;x1 Elderly, x1.25 Midlife, x1.5
;Youthful. Every award goes through
;here. The score width (4 digits,
;9999) is only in SCORE, ADDSCORE,
;SETSEG and FILSCR.
;Destroys A,BC,DE,HL
;=====================================
AWARD:
  LD   HL,0
  LD   A,(SPDSEL)
  OR   A
  JR   Z,AW2       ;Elderly: no bonus
  LD   B,A
AW1:
  ADD  HL,DE       ;HL = DE * SPDSEL
  DJNZ AW1
  SRL  H
  RR   L           ;/2
  SRL  H
  RR   L           ;/4, rounded down
AW2:
  ADD  HL,DE       ;Points + bonus
  EX   DE,HL
  CALL ADDSCORE
  RET
;
