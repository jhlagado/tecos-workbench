;=====================================
;MAIN LOOP
;=====================================
START:
  LD   (STACK),SP  ;To get back to MON3
  XOR  A
  LD   (SPDSEL),A  ;Elderly
  LD   (LENSEL),A  ;Adder
  LD   HL,SEGBUF
  LD   B,6
  CALL FILLB       ;7-seg blank
NEWGAME:
  LD   SP,(STACK)  ;Forget old calls
  CALL MENU        ;Title, story, setup
  LD   A,(QUIT)
  OR   A
  JR   NZ,QUITGAME ;AD on the title
  CALL INITALL     ;5 lives and a snake
MAINLOOP:
  CALL REFRESH     ;Show picture once
  CALL SHOWSEG     ;Keep the 7-seg lit
  CALL READKEYS    ;Look, never wait
  LD   A,(QUIT)
  OR   A
  JR   NZ,MLPAUSE  ;AD: pause
  LD   HL,FRAMES
  DEC  (HL)        ;Count down frames
  JR   NZ,MAINLOOP ;Not yet
  LD   A,(STEPS)
  LD   (HL),A      ;Reload counter
  CALL UPDATE      ;Move one step
  LD   A,(QUIT)
  OR   A
  JR   NZ,NEWGAME  ;AD: flash, door, end
  CALL DRAW        ;Rebuild picture
  JR   MAINLOOP
MLPAUSE:
  CALL PAUSE       ;Until a direction
  LD   A,(QUIT)
  OR   A
  JR   NZ,NEWGAME  ;AD again: title
  JR   MAINLOOP
;QUITGAME: only AD on the title
;comes here; AD in a game goes back
;to the title through NEWGAME.
QUITGAME:
  LD   SP,(STACK)
  CALL RGBOFF      ;Matrix dark
  XOR  A
  OUT  (DIGITP),A  ;7-seg and speaker off
  OUT  (SEGP),A
  RET              ;Back to MON3
;
;=====================================
;INITALL: a fresh game, 5 lives,
;score 0, no plates pressed, the
;golden scarab back. A lost life uses
;INITGAME and keeps all of these.
;=====================================
INITALL:
  LD   A,STARTLV
  LD   (LIVES),A
  XOR  A
  LD   (SCORE),A   ;Score starts at 0
  LD   (SCORE+1),A
  LD   (WON),A     ;Not yet exited
  LD   (PLATEN),A  ;No plates pressed
  LD   HL,PLATEUP
  LD   B,NPLATES
  CALL FILLB
  LD   (FIXEAT+GOLDI),A
  LD   A,STARTLEN
  LD   (PEAKLEN),A ;Not on a death
  LD   A,EXITTST
  OR   A
  JR   NZ,IATEST   ;Test: by plate 4
  LD   A,STROOM
  JR   IAROM
IATEST:
  LD   A,1
  LD   (PLATEUP),A ;Plates 1 to 3 done
  LD   (PLATEUP+1),A
  LD   (PLATEUP+2),A
  LD   A,NPLATES-1
  LD   (PLATEN),A
  LD   A,TSTRM
IAROM:
  LD   (CURROM),A
  CALL SETMAP
  CALL SHOWSET     ;LCD: the settings
  LD   HL,VISIT
  LD   B,NROOMS
  XOR  A
  CALL FILLB
  CALL RESETBTL    ;Every beetle back
  LD   HL,VISIT
  LD   A,(CURROM)  ;Start room: no 100
  ADD  A,L
  LD   L,A
  LD   A,1
  LD   (HL),A
  CALL INITGAME
  RET
;
;RESETBTL: put every room's beetles
;back: none eaten, none placed, no
;respawn waiting, and the 12 red
;beetles in the Fountain of Youth
;back too (not the golden scarab).
;Used by a new game and by a death.
;Destroys A,B,HL
RESETBTL:
  XOR  A
  LD   (BTLEATN),A
  LD   HL,BTLDONE
  LD   B,16
  CALL FILLB
  LD   HL,FIXEAT
  LD   B,NRED
  CALL FILLB
  LD   A,NOBTL
  LD   HL,BTLPOS
  LD   B,16
  CALL FILLB
  LD   HL,BTLNEXT
  LD   B,16
  CALL FILLB
  RET
;
;FILLB: fill B bytes at HL with A.
;Destroys B,HL
FILLB:
  LD   (HL),A
  INC  HL
  DJNZ FILLB
  RET
;
;=====================================
;INITGAME: starting snake in
;CURROM. A death sets CURROM to 0
;first. Keeps lives, score, visited
;rooms and the plates (DIE resets
;beetles). Every life starts paused:
;the snake waits for a direction.
;=====================================
INITGAME:
  LD   A,NODIR
  LD   (DDIR),A    ;No deferred turn
  LD   A,EXITTST
  OR   A
  JR   Z,IGSTART   ;Normal start strip
  LD   A,(CURROM)
  CP   TSTRM       ;Only in the test room
  JR   NZ,IGSTART
  LD   C,A
  LD   A,TSTDIR
  LD   (DIR),A     ;Beside plate 4
  LD   (NDIR),A
  LD   A,TSTPOS
  LD   E,A         ;E = test tail
  JR   IGFILL
IGSTART:
  LD   A,(CURROM)
  LD   C,A         ;C = this room
  LD   E,STARTPOS  ;E = tail pos
  LD   A,STARTDIR
  LD   (DIR),A     ;Start heading
  LD   (NDIR),A
IGFILL:
  LD   A,E
  LD   B,STARTLEN
  LD   HL,BUF      ;Fill pos and room
INIT1:
  LD   (HL),A      ;Position
  LD   H,RBUF/256
  LD   (HL),C      ;Same room as head
  LD   H,BUF/256
  INC  L
  PUSH BC
  PUSH HL
  CALL NEXTPOS     ;Next cell in DIR
  POP  HL
  POP  BC
  DJNZ INIT1
  LD   A,STARTLEN-1
  LD   (HEADI),A   ;Head = last one
  LD   A,STARTLEN
  LD   (LEN),A
  LD   A,(STEPS)
  LD   (FRAMES),A
  XOR  A
  LD   (QUIT),A
  CALL SETBTL      ;This room's beetle
  CALL SHOWREQ     ;LCD beetles needed
  CALL SHOWNAME    ;LCD room name
  CALL DRAW
  CALL PAUSE       ;Wait for a direction
  RET
;
;=====================================
;PAUSE: hold the game, picture lit,
;until a direction key that is not
;straight back. LCD line 2 says so.
;AD again sets QUIT and returns (to
;the title). Used by AD in play and
;at the start of every life.
;Destroys A,BC,DE,HL,IX
;=====================================
PAUSE:
  XOR  A
  LD   (QUIT),A
  LD   HL,PAUSELN
  LD   C,LCDROW2
  CALL LINE        ;" PAUSED: move to go"
  LD   A,NODIR
  LD   (NDIR),A    ;Wait for a new one
  LD   (DDIR),A    ;No late turn
PS1:
  LD   A,(STEPS)
;Never a late key: SETDIR then checks
;the key against DIR, the way the
;snake last moved.
  LD   (FRAMES),A
  CALL REFRESH     ;Picture stays on
  CALL SHOWSEG
  CALL READKEYS
  LD   A,(QUIT)
  OR   A
  RET  NZ          ;AD again: title
  LD   A,(NDIR)
  CP   NODIR
  JR   Z,PS1       ;Still waiting
PSGO:
  LD   A,1
  LD   (FRAMES),A  ;Step straight away
  LD   HL,BLANKLN
  LD   C,LCDROW2
  CALL LINE        ;Line 2 blank again
  RET
;
;=====================================
;READKEYS: look once, never wait.
;Wanted direction is latched in NDIR,
;or in DDIR if this is a late key.
;Destroys A,BC,DE,IX
;=====================================
READKEYS:
;-- 1) Keypad via MON3 scanKeys --
  LD   C,SCANKEYS
  RST  $10
  JR   NC,RKARROW  ;No new key
  CP   KEYAD
  JR   NZ,RKHEX
  LD   A,1         ;AD = leave the game
  LD   (QUIT),A
  RET
RKHEX:
  LD   E,UP
  CP   $06         ;6 = up
  JR   Z,SETDIR
  LD   E,LEFT
  CP   $01         ;1 = left
  JR   Z,SETDIR
  LD   E,DOWN
  CP   $02         ;2 = down
  JR   Z,SETDIR
  LD   E,RIGHT
  CP   $03         ;3 = right
  JR   Z,SETDIR
;-- 2) Matrix arrows: row A8 --
RKARROW:
  LD   BC,ARROWS
  IN   A,(C)       ;0 = pressed
  CPL              ;Now 1 = pressed
  LD   E,UP
  BIT  3,A
  JR   NZ,SETDIR
  LD   E,DOWN
  BIT  4,A
  JR   NZ,SETDIR
  LD   E,LEFT
  BIT  5,A
  JR   NZ,SETDIR
  LD   E,RIGHT
  BIT  6,A
  JR   NZ,SETDIR
;-- 3) Joystick: row A11 --
  LD   B,JOYROW
  IN   A,(C)
  CPL
  LD   E,UP
  BIT  0,A
  JR   NZ,SETDIR
  LD   E,DOWN
  BIT  1,A
  JR   NZ,SETDIR
  LD   E,LEFT
  BIT  2,A
  JR   NZ,SETDIR
  LD   E,RIGHT
  BIT  3,A
  JR   NZ,SETDIR
  RET              ;Nothing pressed
;
;SETDIR: E = wanted direction.
;Opposites differ by 2. A late key
;(FRAMES < LATEN) is stored in DDIR
;and checked against NDIR, the dir
;that will be in force when it is
;used. An early key goes in NDIR and
;is checked against DIR, as before.
;LATEN 0: never carry, so every
;key would be early.
SETDIR:
  LD   A,(LATEN)
  LD   B,A
  LD   A,(FRAMES)
  CP   B           ;Late window?
  JR   C,SETLATE
  LD   A,(DIR)
  XOR  E
  CP   2
  RET  Z           ;Reverse: ignore
  LD   A,E
  LD   (NDIR),A    ;Latch for next step
  RET
SETLATE:
  LD   A,(NDIR)    ;Will be in force
  XOR  E
  CP   2
  RET  Z           ;Reverse: ignore
  LD   A,E
  LD   (DDIR),A    ;Hold for the step after
  RET
;
;=====================================
;UPDATE: apply NDIR, then promote a
;deferred DDIR for the step after.
;NEXTPOS may change room. A wall or
;a bite kills before the head is
;stored. If the square is free, store
;the new head. On the beetle, grow,
;score it if past PEAKLEN, and play
;the eat sound; otherwise a short
;step tick.
;Destroys A,BC,DE,HL,IX
;=====================================
UPDATE:
  LD   A,(NDIR)
  LD   (DIR),A     ;Apply latched dir
  LD   A,(DDIR)
  CP   NODIR       ;A deferred turn?
  JR   Z,UPD0
  LD   (NDIR),A    ;Use it next step
  LD   A,NODIR
  LD   (DDIR),A
UPD0:
  LD   A,(CURROM)
  LD   (OLDROM),A
  LD   H,BUF/256
  LD   A,(HEADI)
  LD   L,A         ;HL = head entry
  LD   A,(HL)      ;A = head pos
  CALL NEXTPOS     ;A = new head pos
  LD   E,A
  LD   A,(WON)
  OR   A
  JP   NZ,WINGAME  ;Left through the exit
  LD   A,(OLDROM)
  LD   HL,CURROM
  CP   (HL)        ;Changed room?
  JR   Z,UPD1
  PUSH DE
  CALL ENTER
  POP  DE
UPD1:
  CALL FIXBTL      ;Room 16 beetles
  CALL ONWALL      ;A blue wall?
  JP   Z,DIE       ;Yes: flash + restart
  CALL HITSELF     ;About to bite?
  JP   Z,DIE       ;Yes: flash + restart
  LD   A,(HEADI)
  INC  A           ;Next slot...
  AND  BUFMASK     ;...63 wraps to 0
  LD   (HEADI),A
  LD   L,A
  LD   H,BUF/256
  LD   (HL),E      ;Store new head
  LD   H,RBUF/256
  LD   A,(CURROM)
  LD   (HL),A      ;And its room
  CALL PRESS       ;A pressure plate?
  LD   A,(BEETLE)
  CP   E           ;Head on the beetle?
  JR   Z,UPDEAT
  CALL DOTICK      ;Quiet step tick
  RET
UPDEAT:
  LD   A,(CURROM)
  CP   SECRM
  JR   NZ,UPDGROW
  LD   A,(FIXI)
  CP   GOLDI       ;The golden scarab?
  JP   Z,GOLDEN    ;A life, no growth
UPDGROW:
  LD   A,(LEN)
  CP   BUFSIZE     ;Already full size?
  JR   NC,UPD9
  INC  A
  LD   (LEN),A     ;Grow by one
;A beetle pays only if the snake is
;now longer than it has ever been in
;this game (PEAKLEN). After a death
;it regrows for nothing until it
;passes its old best, so dying and
;eating the beetles again cannot
;farm points.
UPD9:
  LD   HL,PEAKLEN
  LD   A,(LEN)     ;New length
  CP   (HL)
  JR   C,UPDBTL    ;Shorter: no points
  JR   Z,UPDBTL    ;Same: no points
  LD   (HL),A      ;A new best
  LD   HL,0        ;HL = BTLSCR * LEN
  LD   E,A
  LD   D,0
  LD   B,BTLSCR
UPDSC:
  ADD  HL,DE
  DJNZ UPDSC
  EX   DE,HL
  CALL AWARD       ;x the speed
UPDBTL:
  CALL EATBTL      ;This room's beetle
  CALL SETBTL      ;No instant respawn
  CALL DOEAT       ;Longer eat sound
  CALL SHOWREQ     ;LCD beetles needed
  LD   HL,OPENAT
  LD   A,(LEN)
  CP   (HL)        ;Just long enough?
  RET  NZ
  CALL DOORANI     ;Door scene
  RET
;
