;=====================================
;DRAW: clear the FB, plot the walls,
;any purple floor motifs, the yellow
;exit if this is its room, the
;Fountain of Youth's beetles, the
;beetle,
;then every segment whose
;room is CURROM (green, head white
;on top). Segments in other rooms are
;not drawn. Then refresh the 7-seg
;buffer (score and lives).
;Destroys A,BC,DE,HL
;=====================================
DRAW:
  CALL FBCLEAR
  CALL DRAWMAP     ;Blue walls first
  CALL DRAWDEC     ;Purple floor motifs
  CALL DRAWEXIT    ;Yellow exit, if any
  CALL DRAWFIX     ;Room 16 beetles
  LD   A,(BEETLE)
  CP   NOBTL       ;Any beetle?
  JR   Z,DRW0
  CALL POSXY
  CALL CLRPIX      ;Over a motif
  LD   A,BTLCOL
  CALL PLOT        ;Red beetle
DRW0:
  LD   A,(HEADI)
  LD   L,A         ;L = head index
  LD   A,(LEN)
  LD   B,A         ;B = segments to draw
DRW1:
  PUSH BC
  PUSH HL
  LD   H,RBUF/256
  LD   A,(HL)      ;This segment's room
  LD   C,A
  LD   A,(CURROM)
  CP   C
  JR   NZ,DRW2     ;Other room: skip
  LD   H,BUF/256
  LD   A,(HL)      ;A = segment pos
  CALL POSXY       ;B = x, C = y
  CALL CLRPIX      ;Over a motif
  LD   A,BODYCOL
  CALL PLOT
DRW2:
  POP  HL
  POP  BC
  LD   A,L
  DEC  A           ;Step back one slot...
  AND  BUFMASK     ;...0 wraps to 63
  LD   L,A
  DJNZ DRW1
  LD   H,RBUF/256
  LD   A,(HEADI)
  LD   L,A
  LD   A,(HL)
  LD   C,A
  LD   A,(CURROM)
  CP   C           ;Head in this room?
  JR   NZ,DRW3
  LD   H,BUF/256
  LD   A,(HL)      ;A = head pos
  CALL POSXY
  CALL CLRPIX      ;Over a motif
  LD   A,HEADCOL   ;Green OR white
  CALL PLOT        ;= white
DRW3:
  CALL SETSEG      ;Score and lives
  RET
;
;DRAWMAP: plot every CURMAP bit that
;is 1 as a WALLCOL pixel, bit 7 = left.
;Destroys A,BC,DE,HL
DRAWMAP:
  LD   HL,(CURMAP)
  LD   C,0         ;C = y
DMAP1:
  LD   E,(HL)      ;E = row bits
  LD   B,0         ;B = x
DMAP2:
  RL   E           ;Next bit -> CY
  JR   NC,DMAP3    ;0 = empty
  CALL ONEXIT      ;Closed exit dots
  JR   Z,DMAP3     ;Yellow, not blue
  PUSH BC
  PUSH HL
  PUSH DE
  LD   A,WALLCOL
  CALL PLOT        ;B = x, C = y
  POP  DE
  POP  HL
  POP  BC
DMAP3:
  INC  B
  LD   A,B
  CP   8
  JR   NZ,DMAP2    ;Next column
  INC  HL
  INC  C
  LD   A,C
  CP   8
  JR   NZ,DMAP1    ;Next row
  RET
;
;DRAWDEC: plot FLOORCOL (purple)
;on every DECOS bit that is not
;also a wall. A DECOS bit on a wall
;repaints that wall YWALCOL. Snake
;and beetle are drawn later and
;replace the pixel.
;Destroys A,BC,DE,HL
;=====================================
DRAWDEC:
  LD   HL,(CURDEC)
  LD   C,0         ;C = y
DDEC1:
  PUSH HL
  LD   HL,(CURMAP)
  LD   B,0
  LD   A,C         ;Row offset
  ADD  A,L
  LD   L,A
  JR   NC,DDEC1A
  INC  H
DDEC1A:
  LD   D,(HL)      ;D = wall bits
  POP  HL
  LD   E,(HL)      ;E = deco bits
  LD   B,0         ;B = x
DDEC2:
  RL   D           ;Wall bit -> CY
  JR   C,DDECSK    ;Wall: skip
  RL   E           ;Deco bit -> CY
  JR   NC,DDEC3    ;No motif
  PUSH BC
  PUSH HL
  PUSH DE
  LD   A,FLOORCOL
  CALL PLOT        ;Purple floor
  POP  DE
  POP  HL
  POP  BC
  JR   DDEC3
DDECSK:
  RL   E           ;Deco bit -> CY
  JR   NC,DDEC3    ;Plain blue wall
  PUSH BC
  PUSH HL
  PUSH DE
  CALL CLRPIX      ;Blue off
  LD   A,YWALCOL
  CALL PLOT        ;Yellow wall
  POP  DE
  POP  HL
  POP  BC
DDEC3:
  INC  B
  LD   A,B
  CP   8
  JR   NZ,DDEC2
  INC  HL
  INC  C
  LD   A,C
  CP   8
  JR   NZ,DDEC1
  RET
;
;ONEXIT: B = x, C = y. Z if this
;square is one of the three closed
;exit dots in CURROM, else NZ.
;Keeps BC,DE,HL. Destroys A
;=====================================
ONEXIT:
  LD   A,(CURROM)
  CP   EXITRM
  RET  NZ          ;Not the exit room
  LD   A,B
  CP   EXITX
  RET  NZ          ;Wrong column
  LD   A,C
  CP   EXITY
  RET  C           ;Above the 3
  CP   EXITY+3
  JR   C,OEHIT     ;y = 2, 3 or 4
  OR   $01         ;Below the 3
  RET
OEHIT:
  XOR  A           ;Z = an exit dot
  RET
;
;DRAWEXIT: the 3 closed yellow dots
;in the exit room, on the east
;outer wall. Other rooms: nothing.
;Destroys A,BC,DE,HL
;=====================================
DRAWEXIT:
  LD   A,(CURROM)
  CP   EXITRM
  RET  NZ
  LD   C,EXITY
  LD   B,EXITX
DX1:
  LD   HL,OPENAT
  LD   A,(LEN)
  CP   (HL)
  JR   C,DXDRAW    ;Still closed
  LD   A,C
  CP   EXITY+1     ;Middle dot?
  JR   Z,DXSKIP    ;Open: leave it dark
DXDRAW:
  PUSH BC
  LD   A,EXITCOL
  CALL PLOT
  POP  BC
DXSKIP:
  INC  C
  LD   A,C
  CP   EXITY+3
  JR   NZ,DX1
  RET
;
;FBCLEAR: all 24 bytes = 0 (all off)
;Destroys A,B,HL
FBCLEAR:
  LD   HL,FB
  LD   B,24
  XOR  A
FBC1:
  LD   (HL),A
  INC  HL
  DJNZ FBC1
  RET
;
;PLOT: B = x, C = y, A = colour
;Colour bit 0 red, 1 green, 2 blue.
;Lights the pixel (never clears it).
;Keeps BC. Destroys A,DE,HL
PLOT:
  PUSH BC
  LD   E,A         ;E = colour bits
  LD   A,$80       ;x = 0 is bit 7
  INC  B
PLT1:
  DEC  B
  JR   Z,PLT2
  RRCA             ;Mask one column right
  JR   PLT1
PLT2:
  LD   D,A         ;D = column mask
  LD   A,C
  AND  $07
  LD   L,A
  LD   H,FB/256    ;HL = red byte, row y
  LD   B,3         ;Red, green, blue
PLT3:
  RR   E           ;Next colour bit
  JR   NC,PLT4
  LD   A,(HL)
  OR   D           ;Light it in this plane
  LD   (HL),A
PLT4:
  LD   A,L
  ADD  A,8         ;Next plane
  LD   L,A
  DJNZ PLT3
  POP  BC
  RET
;
;CLRPIX: B = x, C = y. Clears the
;pixel in all three planes so a
;later PLOT can set a clean colour.
;Keeps BC. Destroys A,DE,HL
;=====================================
CLRPIX:
  PUSH BC
  LD   A,$80
  INC  B
CL1:
  DEC  B
  JR   Z,CL2
  RRCA
  JR   CL1
CL2:
  CPL              ;Mask to clear
  LD   D,A
  LD   A,C
  AND  $07
  LD   L,A
  LD   H,FB/256
  LD   B,3
CL3:
  LD   A,(HL)
  AND  D
  LD   (HL),A
  LD   A,L
  ADD  A,8
  LD   L,A
  DJNZ CL3
  POP  BC
  RET
;
;=====================================
;ADDSCORE: DE = points to add. Adds 1
;that many times to the 2-byte packed
;BCD score, using DAA, and caps at
;9999. Later stages can CALL this
;with DE = ROOMSCR or EXITSCR+...
;Destroys A,DE,HL
;=====================================
ADDSCORE:
  LD   A,D
  OR   E
  RET  Z           ;Nothing to add
AS1:
  LD   HL,SCORE+1  ;Tens and ones
  LD   A,(HL)
  ADD  A,1
  DAA              ;Keep it packed BCD
  LD   (HL),A
  DEC  HL          ;Thousands, hundreds
  LD   A,(HL)
  ADC  A,0         ;Carry from the tens
  DAA
  LD   (HL),A
  JR   C,ASCAP     ;Past 9999
  DEC  DE
  LD   A,D
  OR   E
  JR   NZ,AS1
  RET
ASCAP:
  LD   A,$99
  LD   (SCORE),A   ;Hold at 9999
  LD   (SCORE+1),A
  RET
;
;=====================================
;SETSEG: 7-seg buffer. The TEC-1G has
;a group of four digits, a gap, then
;a pair (often green). Left four =
;SCORE in decimal, leading zeros
;blank, except a 0 if the score is 0.
;Right pair: blank and LIVES.
;Destroys A,BC,DE,HL,IX
;=====================================
SETSEG:
  LD   HL,SCORE
  LD   DE,SEGBUF
  LD   C,0         ;0 = still leading
  LD   B,2         ;Two BCD bytes
SS1:
  LD   A,(HL)
  RRCA             ;High nibble first
  RRCA
  RRCA
  RRCA
  CALL SSONE
  LD   A,(HL)
  CALL SSONE
  INC  HL
  DJNZ SS1
  LD   A,C
  OR   A
  JR   NZ,SSLIV    ;Any digit shown?
  LD   A,'0'       ;Score is 0
  LD   C,A2SEG
  RST  $10
  LD   (SEGBUF+3),A
SSLIV:
  XOR  A
                   ;Blank lives tens
  LD   (SEGBUF+4),A
  LD   A,(LIVES)
  ADD  A,'0'
  LD   C,A2SEG
  RST  $10
                   ;Lives, right pair
  LD   (SEGBUF+5),A
  RET
;
;SSONE: low nibble of A -> (DE) as a
;segment pattern. Leading zeros stay
;blank until a non-zero digit. Then
;C is set, so later zeros are shown.
;Advances DE. Destroys A.
SSONE:
  AND  $0F
  JR   NZ,SSDIG    ;Non-zero: show it
  LD   A,C
  OR   A
  JR   NZ,SSZ      ;Already started
  LD   (DE),A      ;A is 0: blank
  INC  DE
  RET
SSZ:
  XOR  A           ;Show a zero
SSDIG:
  ADD  A,'0'
  PUSH BC
  PUSH HL
  LD   C,A2SEG
  RST  $10
  POP  HL
  POP  BC
  LD   (DE),A
  INC  DE
  LD   C,1         ;A digit has appeared
  RET
;
;SHOWSEG: one multiplex of the 7-seg.
;API 10 scanSegments. Destroys A,B,DE
SHOWSEG:
  LD   DE,SEGBUF
  LD   C,SCANSEG
  RST  $10
  RET
;
;=====================================
;DOTICK: short faint step tick.
;Silent if TICK is 0.
;DOEAT: slightly longer eat sound.
;DOCLICK: a low click (a plate).
;DORSND: a long low rumble (the
;secret door).
;All toggle SPKBIT on port DIGITP
;with a short delay loop, then leave
;the speaker and digits off.
;Destroys A,BC,E
;=====================================
DOTICK:
  LD   A,TICK
  OR   A
  RET  Z           ;TICK 0 = no tick
  LD   C,A         ;C = half-cycles
  LD   E,TICKDLY
  JR   SOUND
DOCLICK:
  LD   C,CLKLEN
  LD   E,CLKDLY
  JR   SOUND
DORSND:
  LD   C,DORLEN
  LD   E,DORDLY
  JR   SOUND
DOEAT:
  LD   C,EATLEN
  LD   E,EATDLY
SOUND:
  XOR  A
SND1:
  XOR  SPKBIT
  OUT  (DIGITP),A  ;Toggle the speaker
  LD   B,E
  DJNZ $           ;Pitch delay
  DEC  C
  JR   NZ,SND1
  XOR  A
  OUT  (DIGITP),A  ;Speaker off
  RET
;
;=====================================
;REFRESH: show the FB once, ~2 ms
;Blank the row before changing columns
;so nothing ghosts. Destroys A
;=====================================
REFRESH:
  PUSH BC
  PUSH HL
  LD   HL,FB
  LD   C,$01       ;Row bit, top first
REF1:
  XOR  A
  OUT  (RGBROW),A  ;All rows off
  LD   A,(HL)
  OUT  (RGBRED),A
  PUSH HL
  LD   A,L
  ADD  A,8
  LD   L,A
  LD   A,(HL)
  OUT  (RGBGRN),A
  LD   A,L
  ADD  A,8
  LD   L,A
  LD   A,(HL)
  OUT  (RGBBLU),A
  POP  HL
  LD   A,C
  OUT  (RGBROW),A  ;Light the row
  LD   B,ONTIME
  DJNZ $           ;Keep it lit
  INC  HL
  RLC  C           ;CY after row 8
  JR   NC,REF1
  XOR  A
  OUT  (RGBROW),A  ;Last row off
  POP  HL
  POP  BC
  RET
;
;RGBOFF: blank every latch. Destroys A
RGBOFF:
  XOR  A
  OUT  (RGBROW),A
  OUT  (RGBRED),A
  OUT  (RGBGRN),A
  OUT  (RGBBLU),A
  RET
;
