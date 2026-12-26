;=====================================
;FIXBTL: E = the new head. In the
;Fountain of Youth, if E is one of
;its beetles or the golden scarab,
;not yet eaten, make it BEETLE (so
;UPDATE eats it) and keep its number
;in FIXI. Other rooms: nothing.
;Keeps DE. Destroys A,C,HL
;=====================================
FIXBTL:
  LD   A,(CURROM)
  CP   SECRM
  RET  NZ
  LD   A,NOBTL
  LD   (BEETLE),A
  LD   C,0         ;C = number
FX1:
  LD   A,C
  LD   HL,FIXEAT
  CALL TABIDX
  LD   A,(HL)
  OR   A
  JR   NZ,FX2      ;Eaten already
  LD   A,C
  ADD  A,A         ;2 bytes each
  LD   HL,FIXTAB
  CALL TABIDX
  LD   A,(HL)      ;A = its pos
  CP   E
  JR   NZ,FX2
  LD   (BEETLE),A  ;Eat this one
  LD   A,C
  LD   (FIXI),A
  RET
FX2:
  INC  C
  LD   A,C
  CP   NFIX
  JR   NZ,FX1
  RET
;
;DRAWFIX: in the Fountain of Youth,
;plot each beetle not yet eaten in
;its colour from FIXTAB (red, and
;the golden scarab yellow). Other
;rooms: nothing.
;Destroys A,BC,DE,HL
DRAWFIX:
  LD   A,(CURROM)
  CP   SECRM
  RET  NZ
  LD   C,0         ;C = number
DF1:
  PUSH BC
  LD   A,C
  LD   HL,FIXEAT
  CALL TABIDX
  LD   A,(HL)
  OR   A
  JR   NZ,DF2      ;Eaten
  LD   A,C
  ADD  A,A
  LD   HL,FIXTAB
  CALL TABIDX
  LD   A,(HL)      ;A = pos
  INC  HL
  LD   D,(HL)      ;D = colour
  CALL POSXY       ;B = x, C = y
  LD   A,D
  CALL PLOT
DF2:
  POP  BC
  INC  C
  LD   A,C
  CP   NFIX
  JR   NZ,DF1
  RET
;
;GOLDEN: the head is on the golden
;scarab. One more life (never more
;than MAXLV), no growth and no
;points. It stays eaten for the rest
;of the game, even after a death.
;Destroys A,BC,DE,HL,IX
GOLDEN:
  LD   A,1
  LD   (FIXEAT+GOLDI),A
  LD   A,NOBTL
  LD   (BEETLE),A
  LD   HL,LIVES
  LD   A,(HL)
  CP   MAXLV
  JR   NC,GOLD1    ;Already the most
  INC  (HL)        ;One more life
GOLD1:
  CALL DORSND      ;A long rumble
  LD   HL,LIFELN
  LD   C,LCDROW2
  CALL LINE        ;" An extra life!"
  RET
;
;=====================================
;SHOWNAME: write the current room's
;name on LCD line 1, padded to 20
;characters. One short write on
;each room change, not every frame.
;API 15 then 13. Destroys A,BC,DE,HL
;=====================================
SHOWNAME:
  LD   B,LCDROW1
  LD   C,CMD2LCD
  RST  $10         ;Cursor to row 1
  LD   A,(CURROM)
  LD   HL,NAMES
  CALL TXTIDX      ;HL = name A
  LD   C,STR2LCD
  RST  $10
  RET
;
;ISTRAP: E = pos. Z if this free
;square is a 1-wide dead end (3 or
;more wall or map-edge neighbours),
;else NZ. A doorway that leads into
;the next room counts as open, not
;as an edge. Keeps DE.
;Destroys A,BC,HL
;=====================================
ISTRAP:
  PUSH DE
  LD   C,0         ;C = wall count
  XOR  A           ;A = dir 0
IT1:
  PUSH DE
  PUSH BC
  PUSH AF
  CALL NBRWALL     ;Z = wall or edge
  JR   NZ,IT2
  POP  AF
  POP  BC
  INC  C
  JR   IT3
IT2:
  POP  AF
  POP  BC
IT3:
  POP  DE
  INC  A
  CP   4
  JR   NZ,IT1
  POP  DE
  LD   A,C
  CP   3
  JR   NC,ITHIT    ;3 or 4 sides shut
  OR   $01         ;NZ = not a trap
  RET
ITHIT:
  XOR  A           ;Z = a trap
  RET
;
;NBRWALL: A = dir, E = pos. Z if
;that neighbour is a wall or the
;edge of the tomb, NZ if it is open
;(including a doorway into the next
;room). Destroys A,B,C,HL
;=====================================
NBRWALL:
  PUSH DE
  LD   D,A         ;D = dir
  LD   A,E
  CALL POSXY       ;B = x, C = y
  LD   A,D
  CP   UP
  JR   NZ,NB1
  LD   A,C
  OR   A
  JR   Z,NBEDGE    ;Leave north
  DEC  C
  JR   NBIN
NB1:
  CP   RIGHT
  JR   NZ,NB2
  LD   A,B
  CP   7
  JR   Z,NBEDGE    ;Leave east
  INC  B
  JR   NBIN
NB2:
  CP   DOWN
  JR   NZ,NB3
  LD   A,C
  CP   7
  JR   Z,NBEDGE    ;Leave south
  INC  C
  JR   NBIN
NB3:
  LD   A,B
  OR   A
  JR   Z,NBEDGE    ;Leave west
  DEC  B
NBIN:
  CALL XYPOS       ;A = neighbour pos
  LD   E,A
  CALL ONWALL
  POP  DE
  RET              ;Z/NZ from ONWALL
NBEDGE:
  LD   A,D
  CALL NXTDIR
  JR   C,NBOFF     ;Off the 4x4
  LD   E,A         ;E = neighbour room
  LD   A,D
  CP   UP
  JR   NZ,NBE1
  LD   C,7         ;Opposite edge
  JR   NBELOK
NBE1:
  CP   RIGHT
  JR   NZ,NBE2
  LD   B,0
  JR   NBELOK
NBE2:
  CP   DOWN
  JR   NZ,NBE3
  LD   C,0
  JR   NBELOK
NBE3:
  LD   B,7
NBELOK:
  LD   A,E
  ADD  A,A
  ADD  A,A
  ADD  A,A         ;Room*8
  LD   L,A
  LD   H,0
  LD   DE,ROOMS
  ADD  HL,DE
  LD   A,C
  ADD  A,L
  LD   L,A         ;+ y
  JR   NC,NBEBIT
  INC  H
NBEBIT:
  LD   A,(HL)      ;Row bits
  LD   C,A
  LD   A,$80
  INC  B
NBEB1:
  DEC  B
  JR   Z,NBEB2
  RRCA
  JR   NBEB1
NBEB2:
  AND  C
  POP  DE
  JR   NZ,NBEW     ;A wall
  OR   $01         ;Open doorway
  RET
NBEW:
  XOR  A
  RET
NBOFF:
  POP  DE
  XOR  A           ;Z = tomb edge
  RET
;
;MIDOPEN: B = x, C = y. Z if this
;is the open middle exit cell
;(length at least OPENAT, and this
;is the middle dot in the exit
;room). Keeps BC,DE,HL. Destroys A
;=====================================
MIDOPEN:
  LD   A,(CURROM)
  CP   EXITRM
  JR   NZ,MNO
  LD   A,B
  CP   EXITX
  JR   NZ,MNO
  LD   A,C
  CP   EXITY+1
  JR   NZ,MNO
  PUSH HL
  LD   HL,OPENAT
  LD   A,(LEN)
  CP   (HL)
  POP  HL
  JR   C,MNO       ;Still too short
  XOR  A           ;Z = open
  RET
MNO:
  OR   $01         ;NZ = not that cell
  RET
;
;=====================================
;WINGAME: left through the opening.
;Add the exit bonus, write the LCD
;and the 7-seg, play the ending,
;then wait for a key. Any new key,
;or AD during the ending, goes back
;to the title.
;=====================================
WINGAME:
  LD   DE,EXITSCR
  CALL AWARD       ;x the speed
  LD   A,(LIVES)
  OR   A
  JR   Z,WIN1
  LD   B,A
WINLP:
  PUSH BC
  LD   DE,LIFESCR
  CALL AWARD
  POP  BC
  DJNZ WINLP
WIN1:
  CALL SETSEG
  LD   HL,WINMSG
  CALL SHOWEND
  CALL ENDRUN      ;Snake leaves
  LD   A,(QUIT)
  OR   A
  JP   NZ,NEWGAME  ;AD: to the title
  CALL ENDFAD
  LD   A,(QUIT)
  OR   A
  JP   NZ,NEWGAME
  CALL FBCLEAR
  CALL RGBOFF      ;Matrix ends dark
  CALL WAITKEY
  JP   NEWGAME     ;Same settings
;
;SHOWEND: HL = the 2-line message
;(WINMSG or OVERMSG) for LCD lines 1
;and 2. Line 3 is the score, line 4
;the most this speed could score.
;Destroys A,BC,DE,HL,IX
;=====================================
SHOWEND:
  PUSH HL
  LD   B,LCDCLS
  LD   C,CMD2LCD
  RST  $10
  POP  HL
  LD   C,LCDROW1
  CALL LINE
  LD   C,LCDROW2
  CALL LINE
  LD   HL,SCRLN
  LD   DE,SCORE
  CALL FILSCR      ;" Your SCORE: 1234"
  LD   HL,SCRTXT
  LD   C,LCDROW3
  CALL LINE
  LD   A,(SPDSEL)
  ADD  A,A         ;2 bytes each
  LD   HL,MAXTAB
  CALL TABIDX
  EX   DE,HL       ;DE = this speed's max
  LD   HL,MAXLN
  CALL FILSCR
  LD   HL,SCRTXT
  LD   C,LCDROW4
  CALL LINE
  RET
;
WINMSG:
  DB   "    YOU ESCAPED!    ",0
  DB   " Have your revenge! ",0
OVERMSG:
  DB   "     GAME OVER      ",0
  DB   "     Try Again?     ",0
;The number goes in columns 14-17.
SCRLN:
  DB   " Your SCORE:        ",0
MAXLN:
  DB   "  MAX SCORE:        ",0
;MAXTAB: the best score possible at
;each speed, packed BCD like SCORE:
;every beetle (44: 32 in the tomb
;and 12 in the Fountain of Youth, at
;lengths 4 to 47), every first room
;entry (16, with room 16: the
;Stairway pays nothing), then the
;exit with 6 lives (the golden
;scarab, and no deaths), each award
;rounded down by AWARD. Elderly
;6366, Midlife 7933, Youthful 9538,
;all below 9999. The length setting
;does not change them. Dying cannot
;beat them either: a beetle pays
;only past PEAKLEN (UPDATE).
MAXTAB:
  DB   $63,$66     ;Elderly
  DB   $79,$33     ;Midlife
  DB   $95,$38     ;Youthful
;
;FILSCR: HL = a 20-char line with
;room for a number in columns 14-17,
;DE = a 2-byte packed BCD number
;(SCORE or a MAXTAB entry). Builds
;the line at SCRTXT. Leading zeros
;are blank, but 0 shows as 0.
;Destroys A,BC,DE,HL
