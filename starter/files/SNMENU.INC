;=====================================
;MENU: five LCD screens (MENUN 0-4):
;the title, the story, the keys, the
;7-seg and the settings. GO or Fire 1
;= next screen, AD = back one (on the
;title AD sets QUIT and returns). The
;story scrolls up a line at a time
;(STTICK). On the settings screen up
;and down change the highlighted
;setting and left and right move the
;highlight. GO there sets STEPS, LATEN
;and OPENAT (APPLYSET) and returns.
;The 8x8 shows the closed door.
;Destroys A,BC,DE,HL,IX
;=====================================
MENU:
  XOR  A
  LD   (MENUN),A
  LD   (QUIT),A
  LD   (FOCUS),A   ;Speed highlighted
  LD   (SCRY),A    ;Door fully closed
  LD   (JOYWT),A
  LD   A,$1F
  LD   (JOYOLD),A  ;Wait for a release
  CALL DRAWDR
MNSHOW:
  CALL SHOWSCR     ;This screen's text
MNLOOP:
  CALL REFRESH
  CALL SHOWSEG     ;Last score, if any
  LD   A,(MENUN)
  CP   STORYSC
  CALL Z,STTICK    ;Story: time to move?
  CALL MNJOY       ;Stick or arrows
  JR   NZ,MNPUSH
  LD   C,SCANKEYS
  RST  $10
  JR   NC,MNLOOP   ;No new key
  CP   KEYGO
  JR   Z,MNNEXT
  CP   KEYAD
  JR   Z,MNBACK
  LD   E,1         ;+1: next value
  CP   $06         ;6 = up
  JR   Z,MNCHG
  CP   KEYPLUS
  JR   Z,MNPM
  LD   E,$FF       ;-1: previous value
  CP   $02         ;2 = down
  JR   Z,MNCHG
  CP   KEYMIN
  JR   Z,MNPM
  CP   $01         ;1 = left
  JR   Z,MNFOC
  CP   $03         ;3 = right
  JR   Z,MNFOC
  JR   MNLOOP      ;Other keys: ignore
;MNPM: + or -. On the matrix keyboard
;MON3 gives + and - for the right and
;left arrows, which MNJOY has already
;used to move the highlight. So if an
;arrow is held, ignore the key.
MNPM:
  LD   BC,ARROWS
  IN   A,(C)
  CPL              ;Now 1 = pressed
  AND  $60         ;Left or right arrow?
  JR   NZ,MNLOOP   ;Yes: done by MNJOY
  JR   MNCHG       ;No: the hex + or -
;MNPUSH: A = new pushes from MNJOY.
MNPUSH:
  BIT  4,A
  JR   NZ,MNNEXT   ;Fire 1 = GO
  LD   E,1
  BIT  0,A
  JR   NZ,MNCHG    ;Up = next value
  LD   E,$FF
  BIT  1,A
  JR   NZ,MNCHG    ;Down = previous
  JR   MNFOC       ;Left or right
MNNEXT:
  LD   HL,MENUN
  INC  (HL)
  LD   A,(HL)
  CP   NSCR
  JR   C,MNSHOW    ;Next screen
  CALL APPLYSET    ;Past the last: play
  RET
MNBACK:
  LD   HL,MENUN
  LD   A,(HL)
  OR   A
  JR   Z,MNQUIT    ;On the title
  DEC  (HL)
  JR   MNSHOW
MNQUIT:
  LD   A,1
  LD   (QUIT),A
  RET
;MNFOC: left or right moves the
;highlight between Speed (FOCUS 0)
;and Length (FOCUS 1).
MNFOC:
  LD   A,(MENUN)
  CP   SETSCR
  JR   NZ,MNLOOP   ;Not the settings
  LD   A,(FOCUS)
  XOR  1           ;0 <-> 1
  LD   (FOCUS),A
  JP   MNSHOW
;MNCHG: E = +1 or -1, for the
;highlighted setting. SPDSEL and
;LENSEL sit side by side, so FOCUS
;picks one. 0-2 wraps round: 2+1 = 0,
;0-1 = 2.
MNCHG:
  LD   A,(MENUN)
  CP   SETSCR
  JP   NZ,MNLOOP   ;Not the settings
  LD   HL,SPDSEL
  LD   A,(FOCUS)
  CALL TABIDX      ;SPDSEL or LENSEL
  LD   A,(HL)
  ADD  A,E
  CP   3
  JR   C,MNOK      ;Still 0-2
  CP   $FF
  LD   A,2         ;Below 0: to 2
  JR   Z,MNOK
  XOR  A           ;Above 2: to 0
MNOK:
  LD   (HL),A
  JP   MNSHOW
;
;MNJOY: the joystick and the matrix
;arrows in the menu. It reads the
;same rows as READKEYS: A8 (arrows,
;and the stick on a 4-layer board,
;Fire 1 on bit 2) and A11 (the stick
;on a 2-layer board, Fire 1 on bit
;4). Returns A = new pushes, bit 0
;up, bit 1 down, bit 2 left, bit 3
;right, bit 4 Fire 1, with NZ; or
;A = 0 and Z. After any change the
;input is not read for JOYDLY
;frames, so the bounce of a switch
;counts as one push, and a long hold
;is still one push.
;Destroys A,BC,DE,HL
MNJOY:
  LD   HL,JOYWT
  LD   A,(HL)
  OR   A
  JR   Z,MJREAD
  DEC  (HL)        ;Still settling
  XOR  A
  RET
MJREAD:
  LD   BC,ARROWS
  IN   A,(C)       ;Row A8
  CPL              ;Now 1 = pressed
  LD   D,A
  LD   B,JOYROW
  IN   A,(C)       ;Row A11
  CPL
  LD   E,A
  LD   A,D
  RRCA
  RRCA
  RRCA             ;Arrows to bits 0-3
  OR   E           ;Stick the same way
  AND  $0F         ;Up,down,left,right
  LD   C,A
  LD   A,E
  AND  $10         ;A11 Fire 1 (bit 4)
  OR   C
  LD   C,A
  BIT  2,D         ;A8 Fire 1
  JR   Z,MJ1
  SET  4,C
MJ1:
  LD   HL,JOYOLD
  LD   A,(HL)      ;Bits seen last time
  CP   C
  JR   Z,MJNONE    ;No change
  LD   (HL),C
  CPL
  AND  C           ;Just pushed: Z if 0
  LD   HL,JOYWT
  LD   (HL),JOYDLY ;Let it settle
  RET
MJNONE:
  XOR  A
  RET
;
;APPLYSET: from SPDSEL and LENSEL
;set STEPS, LATEN (STEPS/4) and
;OPENAT. Destroys A,HL
APPLYSET:
  LD   A,(SPDSEL)
  LD   HL,SPDTAB
  CALL TABIDX
  LD   A,(HL)
  LD   (STEPS),A
  SRL  A
  SRL  A           ;A quarter of a step
  LD   (LATEN),A
  LD   A,(LENSEL)
  LD   HL,LENTAB
  CALL TABIDX
  LD   A,(HL)
  LD   (OPENAT),A
  RET
;
;=====================================
;SHOWSCR: the LCD for screen MENUN.
;The title, keys and 7-seg screens
;are 4 lines each in SCREENS (title
;first, then keys, then 7-seg). The
;story and the settings have their
;own routines.
;Destroys A,BC,DE,HL
;=====================================
SHOWSCR:
  LD   A,(MENUN)
  CP   STORYSC
  JR   Z,STSHOW
  CP   SETSCR
  JR   Z,SETSHOW
  OR   A
  JR   Z,SSTXT     ;Title: text 0
  DEC  A           ;Keys 1, 7-seg 2
SSTXT:
  ADD  A,A
  ADD  A,A         ;4 lines a screen
  LD   HL,SCREENS
  CALL TXTIDX      ;HL = first line
  JR   SHOW4
;
;STSHOW: the story from line 1, and
;the first, longer hold (STORY1).
;STDRAW: 4 story lines from STORYN.
;Destroys A,BC,DE,HL
STSHOW:
  XOR  A
  LD   (STORYN),A  ;Lines 1-4 first
  LD   HL,STORY1
  LD   (STORYT),HL
STDRAW:
  LD   A,(STORYN)
  LD   HL,STORY
  CALL TXTIDX      ;HL = top line
SHOW4:
  LD   C,LCDROW1
  CALL LINE
  LD   C,LCDROW2
  CALL LINE
  LD   C,LCDROW3
  CALL LINE
  LD   C,LCDROW4
  CALL LINE
  RET
;
;STTICK: called once a frame on the
;story screen. Counts STORYT down;
;at 0 the story moves up one line
;and the count starts again from
;STORYDL. Once the last line is on
;row 4 it stops and waits for GO.
;Destroys A,BC,DE,HL
STTICK:
  LD   A,(STORYN)
  CP   STLAST
  RET  Z           ;All shown: wait
  LD   HL,(STORYT)
  DEC  HL
  LD   (STORYT),HL
  LD   A,H
  OR   L
  RET  NZ          ;Not yet
  LD   HL,STORYDL
  LD   (STORYT),HL
  LD   HL,STORYN
  INC  (HL)        ;Up one line
  JR   STDRAW
;
;=====================================
;SETSHOW: the settings screen. Line 1
;is the speed, line 3 the length. The
;highlighted name (FOCUS) is shown in
;inverse. The LCD has no inverse
;text, so LOADINV first makes 8
;custom characters, the name's letters
;with every dot swapped, and PUTNAME
;writes those codes instead.
;Destroys A,BC,DE,HL
;=====================================
SETSHOW:
  LD   B,LCDCLS
  LD   C,CMD2LCD
  RST  $10
  CALL FOCNAME     ;HL = highlighted
  CALL LOADINV     ;Its inverse letters
  LD   HL,SPDTXT
  LD   C,LCDROW1
  CALL LINE        ;"Speed: "
  LD   A,(SPDSEL)
  LD   HL,SPDNAM
  CALL NAMIDX
  LD   A,(FOCUS)
  XOR  1           ;1 if Speed is lit
  CALL PUTNAME
  LD   HL,SPDHINT
  LD   C,LCDROW2
  CALL LINE
  LD   HL,LENTXT
  LD   C,LCDROW3
  CALL LINE        ;"Length: "
  LD   A,(LENSEL)
  LD   HL,LENNAM
  CALL NAMIDX
  LD   A,(FOCUS)   ;1 if Length is lit
  CALL PUTNAME
  LD   HL,LENHINT
  LD   C,LCDROW4
  CALL LINE
  RET
;
;FOCNAME: HL = the name that FOCUS
;points at. Destroys A,DE
FOCNAME:
  LD   A,(FOCUS)
  OR   A
  JR   NZ,FN1
  LD   A,(SPDSEL)
  LD   HL,SPDNAM
  JR   NAMIDX
FN1:
  LD   A,(LENSEL)
  LD   HL,LENNAM
;NAMIDX: HL = table of 9-byte names
;(8 letters + 0), A = index.
;HL = name A. Destroys A,E
NAMIDX:
  LD   E,A
  ADD  A,A
  ADD  A,A
  ADD  A,A
  ADD  A,E         ;A * 9
  CALL TABIDX
  RET
;
;LOADINV: HL = an 8-letter name.
;CGRAM character n (command $40 +
;8*n, then 8 data bytes, one per
;row) gets letter n of the name with
;each row XOR $1F: every dot that was
;off is on and every dot that was on
;is off. All 8 rows are swapped, so
;the bottom row is lit too.
;Destroys A,BC,DE,HL
LOADINV:
  PUSH HL
  LD   B,CGRAM     ;Character 0, row 0
  LD   C,CMD2LCD
  RST  $10
  POP  HL
  LD   B,8         ;8 letters, 8 codes
LI1:
  PUSH BC
  PUSH HL
  LD   A,(HL)
  CALL GLYPH       ;HL = its 8 rows
  LD   B,8
LI2:
  LD   A,(HL)
  XOR  $1F         ;Swap the 5 dots
  LD   C,CHR2LCD
  RST  $10         ;Next CGRAM byte
  INC  HL
  DJNZ LI2
  POP  HL
  POP  BC
  INC  HL          ;Next letter
  DJNZ LI1
  RET
;
;GLYPH: A = a capital letter. HL =
;its 8 rows in FONT. A letter not in
;FONT gets the blank at the end.
;Destroys B,DE
GLYPH:
  LD   HL,FONT
  LD   DE,9
GL1:
  CP   (HL)
  JR   Z,GL2       ;Found it
  LD   B,A
  LD   A,(HL)
  CP   ' '
  LD   A,B
  JR   Z,GL2       ;The last: blank
  ADD  HL,DE
  JR   GL1
GL2:
  INC  HL          ;Skip the letter
  RET
;
;PUTNAME: HL = an 8-letter name at
;the cursor. A = 0: normal text.
;A = 1: inverse, letter n is CGRAM
;code n (from LOADINV); a space is
;left as a normal space.
;Destroys A,BC,HL
PUTNAME:
  OR   A
  JR   NZ,PN1
  LD   C,STR2LCD
  RST  $10         ;Normal text
  RET
PN1:
  LD   B,0         ;B = code 0-7
PN2:
  LD   A,(HL)
  OR   A
  RET  Z           ;End of the name
  CP   ' '
  JR   Z,PN3       ;Space: as it is
  LD   A,B         ;Custom code
PN3:
  LD   C,CHR2LCD
  RST  $10
  INC  HL
  INC  B
  JR   PN2
;
;SHOWSET: at the start of a game
;line 3 is the speed and the length,
;e.g. "YOUTHFUL ANACONDA". Line 2 is
;blank, line 1 is the room name and
;line 4 the beetles still needed
;(SHOWNAME and SHOWREQ).
;Destroys A,BC,DE,HL
SHOWSET:
  LD   B,LCDCLS
  LD   C,CMD2LCD
  RST  $10
  LD   B,LCDROW3
  LD   C,CMD2LCD
  RST  $10
  LD   A,(SPDSEL)
  LD   HL,SPDNAM
  CALL NAMIDX
  CALL WORD
  LD   A,' '
  LD   C,CHR2LCD
  RST  $10
  LD   A,(LENSEL)
  LD   HL,LENNAM
  CALL NAMIDX
  CALL WORD
  RET
;
;WORD: HL = a name. Writes it at the
;cursor up to the first space or the
;0. Destroys A,C,HL
WORD:
  LD   A,(HL)
  CP   '!'
  RET  C           ;Space or 0: done
  LD   C,CHR2LCD
  RST  $10
  INC  HL
  JR   WORD
;
;SHOWREQ: LCD line 4 during play. The
;beetles still needed to open the
;exit (OPENAT - LEN, in decimal), or
;"The exit is open!". Called at the
;start of each life and after every
;beetle, never every frame.
;Destroys A,BC,DE,HL
SHOWREQ:
  LD   A,(LEN)
  LD   B,A
  LD   A,(OPENAT)
  SUB  B           ;A = beetles needed
  JR   Z,SRQOPEN
  JR   C,SRQOPEN   ;Longer still: open
  PUSH AF
  LD   HL,REQLN
  LD   DE,SCRTXT
  LD   BC,21
  LDIR             ;Copy the line
  POP  AF
  LD   B,'0'       ;B = tens digit
SRQ1:
  CP   10
  JR   C,SRQ2
  SUB  10
  INC  B
  JR   SRQ1
SRQ2:
  ADD  A,'0'
  LD   (SCRTXT+16),A
  LD   A,B
  CP   '0'
  JR   NZ,SRQ3
  LD   A,' '       ;No leading 0
SRQ3:
  LD   (SCRTXT+15),A
  LD   HL,SCRTXT
  JR   SRQSHOW
SRQOPEN:
  LD   HL,EXITLN
SRQSHOW:
  LD   C,LCDROW4
  CALL LINE
  RET
;
;LINE: C = LCD address, HL = text
;(ending in a 0). Writes it there,
;then HL = the next text (21 bytes
;on, so use it for 20-char lines).
;Destroys A,BC,DE
LINE:
  PUSH HL
  LD   B,C
  LD   C,CMD2LCD
  RST  $10         ;Cursor to C
  POP  HL
  PUSH HL
  LD   C,STR2LCD
  RST  $10
  POP  HL
  LD   DE,21
  ADD  HL,DE       ;Next text
  RET
;
;TXTIDX: HL = table of 21-byte
;texts, A = index. HL = text A.
;Destroys A,DE
TXTIDX:
  OR   A
  RET  Z
  LD   DE,21
TXI1:
  ADD  HL,DE
  DEC  A
  JR   NZ,TXI1
  RET
;
