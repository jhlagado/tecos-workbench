;=====================================
;SETMAP: copy this room's 8 bytes at
;ROOMS + CURROM*8 to MAPRAM and its 8
;at DECOS + CURROM*8 to DECRAM, and
;point CURMAP and CURDEC at the
;copies. Then SECRET changes the
;copies for the plates and the door.
;Call it again after a plate.
;Destroys A,BC,DE,HL
;=====================================
SETMAP:
  LD   A,(CURROM)
  ADD  A,A
  ADD  A,A
  ADD  A,A         ;*8
  LD   E,A
  LD   D,0
  PUSH DE
  LD   HL,ROOMS
  ADD  HL,DE
  LD   DE,MAPRAM
  LD   BC,8
  LDIR             ;Walls to RAM
  POP  DE
  LD   HL,DECOS
  ADD  HL,DE
  LD   DE,DECRAM
  LD   BC,8
  LDIR             ;Decorations to RAM
  LD   HL,MAPRAM
  LD   (CURMAP),HL
  LD   HL,DECRAM
  LD   (CURDEC),HL
  CALL SECRET      ;Plates and the door
  RET
;
;SECRET: in the RAM copies, clear the
;purple bit of every pressed plate in
;this room (it is drawn as plain
;floor from now on), and once all 4
;are pressed unlock the secret door
;in DOORRM: clear its wall bit and
;set its purple bit, so it is drawn
;as purple floor you can go over.
;Destroys A,BC,DE,HL
SECRET:
  LD   HL,PLATES
  LD   DE,PLATEUP
  LD   B,NPLATES
SEC1:
  LD   A,(DE)
  OR   A
  JR   Z,SEC2      ;Not pressed
  LD   A,(CURROM)
  CP   (HL)
  JR   NZ,SEC2     ;Another room
  INC  HL
  LD   A,(HL)      ;A = plate pos
  DEC  HL
  PUSH HL
  LD   HL,DECRAM
  CALL CLRBIT      ;Purple off
  POP  HL
SEC2:
  INC  HL
  INC  HL          ;Next room, pos
  INC  DE
  DJNZ SEC1
  LD   A,(PLATEN)
  CP   NPLATES
  RET  NZ          ;Door still shut
  LD   A,(CURROM)
  CP   DOORRM
  RET  NZ
  LD   A,DOORPOS
  LD   HL,MAPRAM
  CALL CLRBIT      ;Not a wall now
  LD   A,DOORPOS
  LD   HL,DECRAM
  CALL BITMSK
  OR   (HL)        ;Purple: unlocked
  LD   (HL),A
  RET
;
;CLRBIT: A = pos, HL = an 8-byte map.
;Clear that square's bit.
;Keeps BC,DE. Destroys A,HL
CLRBIT:
  CALL BITMSK
  CPL              ;All but that bit
  AND  (HL)
  LD   (HL),A
  RET
;
;BITMSK: A = pos, HL = an 8-byte map.
;HL = its row byte, A = the mask of
;that square's bit.
;Keeps BC,DE
BITMSK:
  PUSH BC
  CALL POSXY       ;B = x, C = y
  LD   A,C
  CALL TABIDX      ;HL = map + y
  LD   A,$80       ;x = 0 is bit 7
  INC  B
BM1:
  DEC  B
  JR   Z,BM2
  RRCA
  JR   BM1
BM2:
  POP  BC
  RET
;
;ONPLATE: E = pos. Z if a pressure
;plate (pressed or not) in CURROM is
;at E, with B = NPLATES - its number.
;Else NZ. Keeps DE. Destroys A,B,HL
ONPLATE:
  LD   HL,PLATES
  LD   B,NPLATES
OP1:
  LD   A,(CURROM)
  CP   (HL)
  INC  HL          ;Flags unchanged
  JR   NZ,OP2      ;Another room
  LD   A,(HL)
  CP   E
  RET  Z           ;Z = a plate
OP2:
  INC  HL
  DJNZ OP1
  OR   $01         ;NZ = no plate
  RET
;
;PRESS: E = the new head. On a plate
;not yet pressed: press it for good
;and play the plate scene. The fourth
;plate also plays the door scene and
;unlocks the secret door. Then SETMAP
;again (the plate is drawn as floor,
;the door purple), redraw the room,
;wait paused for a direction, and say
;what happened on LCD line 2. AD in a
;scene or the pause sets QUIT. Keeps
;DE. Destroys A,BC,HL,IX
PRESS:
  CALL ONPLATE
  RET  NZ          ;Not a plate
  LD   A,NPLATES
  SUB  B           ;A = plate 0-3
  LD   HL,PLATEUP
  CALL TABIDX
  LD   A,(HL)
  OR   A
  RET  NZ          ;Pressed already
  INC  (HL)        ;Pressed for good
  PUSH DE
  LD   HL,PLATEN
  INC  (HL)
  LD   HL,PLATANI
  CALL SCENE       ;Plate sinks, click
  LD   A,(QUIT)
  OR   A
  JR   NZ,PREND    ;AD: to the title
  LD   HL,CLICKLN
  LD   A,(PLATEN)
  CP   NPLATES
  JR   NZ,PRSHOW   ;Not the fourth yet
  LD   HL,DOORSCN
  CALL SCENE       ;Door turns purple
  LD   A,(QUIT)
  OR   A
  JR   NZ,PREND
  LD   HL,DOORLN
PRSHOW:
  PUSH HL
  CALL SETMAP      ;Plate off, door on
  CALL DRAW        ;The room again
  CALL PAUSE       ;Wait for a direction
  POP  HL
  LD   C,LCDROW2
  CALL LINE        ;What happened
PREND:
  POP  DE
  RET
;
;SCENE: play the pictures at HL. Each
;is: hold (frames, 0 = the end), a
;sound (0 none, 1 click, 2 rumble),
;then 24 FB bytes: 8 red rows, 8
;green, 8 blue.
;Stops early if AD sets QUIT.
;Destroys A,BC,DE,HL,IX
SCENE:
  LD   A,(HL)
  OR   A
  RET  Z           ;End of the scene
  LD   B,A         ;B = hold
  INC  HL
  LD   C,(HL)      ;C = sound
  INC  HL
  PUSH BC
  LD   DE,FB
  LD   BC,24
  LDIR             ;Picture to the FB
  POP  BC
  PUSH HL          ;HL = next picture
  LD   A,C
  PUSH BC
  CALL SCNSND      ;Click or rumble
  POP  BC
SCN1:
  PUSH BC
  CALL ANFRM       ;Show it, keys, 7-seg
  POP  BC
  LD   A,(QUIT)
  OR   A
  JR   NZ,SCN2     ;AD: leave now
  DJNZ SCN1
  POP  HL
  JR   SCENE
SCN2:
  POP  HL
  RET
;
;SCNSND: A = 1 click, 2 rumble, else
;nothing. Destroys A,BC,E
SCNSND:
  DEC  A
  JP   Z,DOCLICK
  DEC  A
  JP   Z,DORSND
  RET
;
;NXTROM: A = neighbouring room in
;DIR. CY set if that step would
;leave the 4x4 (no wrap). The secret
;door joins DOORRM (down) and SECRM
;(up); SECRM has no other way out.
;You can only stand on the door
;square once it is unlocked.
;Destroys A,BC,L
NXTROM:
  LD   A,(DIR)
NXTDIR:
  LD   L,A         ;L = direction
  LD   A,(CURROM)
  CP   SECRM
  JR   Z,NRSEC     ;Fountain of Youth
  CP   DOORRM
  JR   NZ,NR0
  LD   A,L
  CP   DOWN
  JR   NZ,NR0
  LD   A,SECRM     ;Down the secret door
  OR   A           ;NC = a room
  RET
NRSEC:
  LD   A,L
  CP   UP
  JR   NZ,NROFF    ;Only back up
  LD   A,DOORRM
  OR   A
  RET
NR0:
  LD   A,L
  CP   UP
  JR   NZ,NR1
  LD   A,(CURROM)
  CP   4
  RET  C           ;Top row: off
  SUB  4
  OR   A           ;NC = a room
  RET
NR1:
  CP   RIGHT
  JR   NZ,NR2
  LD   A,(CURROM)
  LD   B,A
  AND  $03
  CP   3
  SCF
  RET  Z           ;Right col: off
  LD   A,B
  INC  A
  OR   A           ;NC
  RET
NR2:
  CP   DOWN
  JR   NZ,NR3
  LD   A,(CURROM)
  CP   12
  JR   NC,NROFF    ;Bottom row: off
  ADD  A,4
  OR   A
  RET
NR3:
  LD   A,(CURROM)
  LD   B,A
  AND  $03
  JR   Z,NROFF     ;Left col: off
  LD   A,B
  DEC  A
  OR   A
  RET
NROFF:
  SCF
  RET
;
;TABIDX: HL = table, A = index.
;HL += A. Destroys A
TABIDX:
  ADD  A,L
  LD   L,A
  RET  NC
  INC  H
  RET
;
;ENTER: just changed room. Save the
;old room's beetle (not in room 16,
;where they are fixed), set this
;room's beetle, blank LCD line 2,
;and if it is a first visit add
;ROOMSCR. Destroys A,BC,DE,HL,IX
ENTER:
  LD   A,(OLDROM)
  CP   SECRM
  JR   Z,ENT1      ;Nothing to save
  LD   A,(BEETLE)
  LD   C,A
  LD   A,(OLDROM)
  LD   HL,BTLPOS
  CALL TABIDX
  LD   (HL),C
ENT1:
  CALL SETBTL
  CALL SHOWNAME    ;LCD, every entry
  LD   HL,BLANKLN
  LD   C,LCDROW2
  CALL LINE        ;No old message
  LD   A,(CURROM)
  LD   HL,VISIT
  CALL TABIDX
  LD   A,(HL)
  OR   A
  RET  NZ          ;Been here already
  LD   (HL),1
  LD   DE,ROOMSCR
  CALL AWARD       ;x the speed
  RET
;
;EATBTL: eat the current room's beetle.
;Count it, clear the beetle, and if a
;respawn remains, set BTLNEXT to
;BTLEATN+BTLWAIT. In room 16 mark
;beetle FIXI eaten instead.
;Destroys A,C,HL
EATBTL:
  LD   HL,BTLEATN
  INC  (HL)
  LD   A,(CURROM)
  CP   SECRM
  JR   Z,EAT16
  LD   A,(CURROM)
  LD   HL,BTLPOS
  CALL TABIDX
  LD   A,NOBTL
  LD   (HL),A
  LD   (BEETLE),A
  LD   A,(CURROM)
  LD   HL,BTLDONE
  CALL TABIDX
  INC  (HL)
  LD   A,(HL)
  CP   2
  JR   NC,EA2      ;Both eaten
  LD   A,(BTLEATN)
  ADD  A,BTLWAIT
  LD   C,A
  LD   A,(CURROM)
  LD   HL,BTLNEXT
  CALL TABIDX
  LD   (HL),C
  RET
EA2:
  LD   A,(CURROM)
  LD   HL,BTLNEXT
  CALL TABIDX
  LD   A,NOBTL
  LD   (HL),A
  RET
EAT16:
  LD   A,(FIXI)
  LD   HL,FIXEAT
  CALL TABIDX
  LD   (HL),1      ;Eaten
  LD   A,NOBTL
  LD   (BEETLE),A
  RET
;
;SETBTL: beetle for the current room.
;Restore a saved one (or relocate it
;if the restart snake sits on it),
;or spawn the first / the one respawn
;once BTLEATN has reached BTLNEXT.
;Room 16 has none: its beetles are
;fixed (FIXBTL, DRAWFIX).
;Destroys A,BC,DE,HL,IX
SETBTL:
  LD   A,(CURROM)
  CP   SECRM
  JR   Z,BTLNONE   ;Fixed ones only
  LD   HL,BTLPOS
  CALL TABIDX
  LD   A,(HL)
  CP   NOBTL
  JR   Z,BTLTRY
  LD   E,A
  CALL ISFREE
  JR   NZ,BTLUSE   ;Still empty
  CALL NEWBTL      ;On the snake: move it
  JR   BTLSAVE
BTLUSE:
  LD   A,E
  LD   (BEETLE),A
  RET
BTLTRY:
  LD   A,(CURROM)
  LD   HL,BTLDONE
  CALL TABIDX
  LD   A,(HL)
  CP   2
  JR   NC,BTLNONE  ;No more in this room
  OR   A
  JR   Z,BTLSPWN   ;First beetle
  LD   A,(CURROM)
  LD   HL,BTLNEXT
  CALL TABIDX
  LD   A,(BTLEATN)
  CP   (HL)
  JR   C,BTLNONE   ;Not yet
BTLSPWN:
  CALL NEWBTL
BTLSAVE:
  LD   A,(CURROM)
  LD   HL,BTLPOS
  CALL TABIDX
  LD   A,(BEETLE)
  LD   (HL),A
  RET
BTLNONE:
  LD   A,NOBTL
  LD   (BEETLE),A
  RET
;
