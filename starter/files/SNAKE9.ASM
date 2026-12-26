;=====================================
;SNAKE9.Z80  Tutankhamen's Snake
;STAGE 9: extending the game
;TEC-1G, MON3 v1.6, RGB 8x8 add-on
;ASM80. Load HEX, then GO 4000.
;UNTESTED ON HARDWARE
;=====================================
;New: four hidden pressure plates,
;purple like the floor motifs, in
;the Sacred Temple, the Eye of Ra
;(the pupil), the Throne Room and
;the Golden Shrine. Step on one and
;it clicks and goes dark. The fourth
;unlocks a secret door in the Golden
;Shrine's south wall, down to room
;16, the Fountain of Youth: 12 red
;beetles in fixed places and a
;golden scarab worth a life (up to
;6). AD in play pauses (the picture
;stays lit); a direction key goes
;on, a second AD goes to the title.
;Every life starts paused.
;From Stage 8: before each game the
;LCD shows a title, a story that scrolls up a
;line at a time, the keys, the 7-seg
;and one settings screen. GO (or
;Fire 1) goes on, AD goes back (AD on
;the title quits). On the settings
;screen up and down change the
;highlighted setting, shown in
;inverse with custom characters, and
;left and right move the highlight.
;SPEED: Elderly, Midlife or Youthful
;(frames per step). LENGTH: Adder
;16, Python 24 or Anaconda 30 (the
;length that opens the exit). Faster
;speeds pay more: every award is x1,
;x1.25 or x1.5 (rounded down). A
;death costs no points, and a beetle
;pays only past PEAKLEN. After
;the ending or a game over, and a
;key, the title comes back with the
;same settings.
;From Stage 7: the 4x4 tomb, the
;exit in King Tut's Tomb, the door
;scene and the ending. Scarab
;beetles (red) make you grow. Two
;per room; a room can respawn once,
;after BTLWAIT others, and never on
;the edge of a room. A death
;restarts in room 0 with every
;beetle put back. Purple floor
;motifs are decoration only; yellow
;walls kill just like blue ones.
;Beetles never sit on a plate.
;=====================================
;Keys: 6 up, 1 left, 2 down, 3 right
;Matrix: arrows. Joystick ok.
;Head white, body green, beetle red,
;walls blue (some yellow), closed
;exit yellow,
;floor motifs purple (red+blue).
;In play the LCD shows the room name,
;the speed and length, and how many
;beetles are still needed to open
;the exit. At the end it shows "YOU
;ESCAPED!" or "GAME OVER", the score
;and the most this speed can score.
;Menu: GO (Enter, Fire 1) next or
;play, AD (Esc) back. Settings: 6 / 2
;or + / -, or up / down (arrows or
;stick) change; 1 / 3 or left / right
;(arrows or stick) move the
;highlight. In play AD = pause, and
;AD again = to the title. A
;direction key ends a pause.
;Reverse keys are ignored.
;
;The loop, every frame:
;REFRESH, SHOWSEG, READKEYS, count.
;Every STEPS frames: UPDATE, DRAW.
;See lesson9.md for the plates, the
;secret room and the pause.
;=====================================
;
;---- Settings you can change ----
;Speed and length are now chosen in
;the menu; see SPDTAB and LENTAB.
;1 frame is ~3.5 ms (RGB + 7-seg),
;so $80 frames is ~0.45 s/step.
STARTX   EQU  1    ;Tail column 0-7
STARTY   EQU  3    ;Start row 0-7
STARTLEN EQU  3    ;Segments at start
STARTLV  EQU  5    ;Lives at a new game
MAXLV    EQU  6    ;Most lives (golden)
BTLSCR   EQU  3    ;Beetle: this x new LEN
;First beetle, LEN 4: 3*4 = 12 points.
ROOMSCR  EQU  50   ;First entry to a room
;Every award (beetle, room, exit) is
;multiplied by the speed: see AWARD.
EXITSCR  EQU  1000 ;Exit bonus
LIFESCR  EQU  200  ;Per life on exit
BTLWAIT  EQU  4    ;Eats before a respawn
STROOM   EQU  0    ;Starting room
EXITTST  EQU  0    ;1 = test build
;When EXITTST is 1, after the menu
;a new game starts in the Golden
;Shrine with the other 3 plates
;already pressed. The length-3 snake
;is on row 1, heading right, just
;left of the fourth plate at (4,1).
;Press 3 (right): it steps on the
;plate and the secret door unlocks.
;Go round to (4,6), then down
;through the door into the Fountain
;of Youth. A death restarts in the
;Entrance Stairway as usual, with
;the plates and the door kept.
;Assemble with this set to 1 for
;snake9x.hex.
TSTRM    EQU  15   ;Test: Golden Shrine
TSTPOS   EQU  $09  ;Test tail: (1,1)
TSTDIR   EQU  1    ;RIGHT, to the plate
;ADDSCORE caps at 9999. The exit pays
;EXITSCR + LIFESCR per life left.
;The exit opens at the LENGTH from
;the menu, kept in OPENAT.
;The door scene: first the game
;freezes for DOORWT frames (about
;0.7 s) so you see it has stopped.
;Then 9 pictures, the door 0 to 8
;rows up, each held for DOORSTP
;frames. Each frame adds a short
;noise burst, so a frame is about
;6 ms and the lift about 2 s.
DOORWT   EQU  200  ;Frozen frames first
DOORSTP  EQU  36   ;Frames per door row
SCRHALF  EQU  6    ;Scrape halves/frame
;Set SCRHALF to 0 to silence it.
;The story scrolls up one line every
;STORYDL menu frames, after a longer
;first hold of STORY1. A menu frame
;is about 3.5 ms, so 570 is about
;2 s and 430 about 1.5 s.
STORY1   EQU  570  ;First hold, ~2 s
STORYDL  EQU  430  ;Each line, ~1.5 s
;1 frame of the ending is REFRESH +
;SHOWSEG + a key scan, about 3.5 ms.
;ENDDLY is the hold for each step of
;the snake. At 64 it is about 0.22 s
;per step, and the whole ending is
;about 9.5 s. Tune this first if the
;pace feels off.
ENDDLY   EQU  64   ;Frames per ending step
SNLEN    EQU  14   ;Ending snake, 16 max
;The ending world, by row from the
;top: 0-1 sky, 2-3 sand, 4 the black
;edge of the tomb, 5 on down the
;striped corridor. The camera (SCRY
;= world row at the top of the 8x8)
;starts at ENDTOP and pans up with
;the head, PANROWS rows before the
;black edge comes into view.
PANROWS  EQU  5    ;Corridor pan rows
ENDTOP   EQU  4+PANROWS
;The head starts 2 rows below the
;screen, so the empty corridor is
;seen first.
ENDSTW   EQU  ENDTOP+10
ENDHOLD  EQU  128  ;Empty scene hold
FADSTEP  EQU  48   ;Frames per fade level
FADEMAX  EQU  8    ;PWM steps, 8/8 to 0/8
;9 * 48 * 3.5 ms is about 1.5 s.
SKYCOL   EQU  6    ;Sky: green+blue
SANDCOL  EQU  3    ;Sand: yellow
BODYCOL  EQU  2    ;Body: 2 = green
HEADCOL  EQU  7    ;Head: 7 = white
BTLCOL   EQU  1    ;Beetle: 1 = red
WALLCOL  EQU  4    ;Walls: 4 = blue
YWALCOL  EQU  3    ;Yellow walls
FLOORCOL EQU  5    ;Floor motif: purple
FLASHES  EQU  3    ;Red flashes on death
FLTIME   EQU  $28  ;Frames per half-flash
;1 frame ~3.5 ms, so $28 ~140 ms
;3 flashes ~0.8 s (on + off, 3 times)
DEADCOL  EQU  1    ;Death colour: red
;The late-key window is the last
;quarter of a step (LATEN = STEPS/4,
;so $20 at Elderly). A key in it is
;used on the step after this one.
TICK     EQU  4    ;Step tick halves
;Set TICK to 0 to silence the tick.
TICKDLY  EQU  $10  ;Tick delay (pitch)
EATLEN   EQU  $20  ;Eat sound halves
EATDLY   EQU  $28  ;Eat delay (pitch)
CLKLEN   EQU  24   ;Plate click halves
CLKDLY   EQU  $C0  ;Click delay (pitch)
DORLEN   EQU  200  ;Door opening halves
DORDLY   EQU  $F0  ;Door delay (pitch)
STARTPOS EQU  $19  ;Start tail: (1,3)
RIGHT    EQU  1
STARTDIR EQU  RIGHT;Start heading
;Every life starts in room 0 on the
;length-3 strip from STARTPOS along
;STARTDIR: (1,3) (2,3) (3,3) in the
;Entrance Stairway. Keep that strip
;clear of walls when you edit the
;map at ROOMS.
;
;---- MON3 API: LD C,n then RST $10 ----
SCANKEYS EQU  16   ;No wait. CY = new key
KEYPLUS  EQU  $10  ;+ key (right arrow)
KEYMIN   EQU  $11  ;- key (left arrow)
KEYGO    EQU  $12  ;GO key (or Enter)
KEYAD    EQU  $13  ;AD key (or Esc)
RANDOM   EQU  49   ;A = random 0-255
;RANDOM also destroys B (and IX).
A2SEG    EQU  6    ;ASCII in A -> seg in A
SCANSEG  EQU  10   ;scanSegments, DE=buf
STR2LCD  EQU  13   ;stringToLCD, HL=text
CHR2LCD  EQU  14   ;charToLCD, A=char
CMD2LCD  EQU  15   ;commandToLCD, B=cmd
LCDROW1  EQU  $80  ;LCD row 1, column 1
LCDROW2  EQU  $C0  ;LCD row 2, column 1
LCDROW3  EQU  $94  ;LCD row 3, column 1
LCDROW4  EQU  $D4  ;LCD row 4, column 1
LCDCLS   EQU  $01  ;Clear, cursor home
CGRAM    EQU  $40  ;+8*n: custom char n
;
;---- Ports ----
DIGITP   EQU  $01  ;7-seg digits + speaker
SEGP     EQU  $02  ;7-seg segments
SPKBIT   EQU  $80  ;Speaker on DIGITP
RGBROW   EQU  $05  ;Row select, bit 0 top
RGBRED   EQU  $06  ;Red, bit 7 = left
RGBGRN   EQU  $F8  ;Green
RGBBLU   EQU  $F9  ;Blue
ONTIME   EQU  $40  ;Row lit time
ARROWS   EQU  $FEFE;B=$FE (A8) C=port
JOYROW   EQU  $F7  ;A11 = joystick line
;
;---- Directions (clockwise) ----
UP       EQU  0
DOWN     EQU  2
LEFT     EQU  3
;
;---- RAM ($1000-$3FFF is free) ----
FB       EQU  $2000;24 byte framebuffer
DIR      EQU  $2018;Direction now
NDIR     EQU  $2019;Direction next step
FRAMES   EQU  $201A;Frames to next step
QUIT     EQU  $201B;Non zero = quit
HEADI    EQU  $201C;BUF index of head
LEN      EQU  $201D;Snake length
BUF      EQU  $2100;Ring buffer, 64 pos
RBUF     EQU  $2200;Ring, 64 room nums
BUFMASK  EQU  $3F  ;Index AND $3F = 0-63
BUFSIZE  EQU  64   ;Longest snake
BEETLE   EQU  $201E;Beetle pos, $FF=none
NOBTL    EQU  $FF  ;No beetle on board
TRIES    EQU  32   ;Random goes first
FLASHN   EQU  $201F;Flashes left (death)
SEGBUF   EQU  $2020;6 bytes, left first
LIVES    EQU  $2026;Lives left
DDIR     EQU  $2027;Deferred dir, $FF=none
NODIR    EQU  $FF  ;No deferred direction
SCORE    EQU  $2028;2 bytes packed BCD
;SCORE+0 = thousands,hundreds
;SCORE+1 = tens,ones. Cap 9999.
CURROM   EQU  $202A;Current room 0-16
OLDROM   EQU  $202B;Room at step start
CURMAP   EQU  $202C;Ptr to 8-byte map
BTLEATN  EQU  $202E;Beetles eaten, 0-44
WON      EQU  $202F;Non zero = exited
MAPRAM   EQU  $2030;8 bytes, room walls
DECRAM   EQU  $2038;8 bytes, room decos
BTLPOS   EQU  $2040;16 bytes, beetle pos
BTLDONE  EQU  $2050;16 bytes, eaten 0-2
BTLNEXT  EQU  $2060;16 bytes, respawn at
SCRY     EQU  $2070;Camera row / door
FADE     EQU  $2071;PWM duty, 0-8
ANCNT    EQU  $2072;PWM frame count
NOISE    EQU  $2073;Scrape noise seed
CURDEC   EQU  $2075;Ptr to 8-byte deco
SCRTXT   EQU  $2080;21 byte score line
ENDX     EQU  $20A0;16 bytes, ending x
ENDW     EQU  $20B0;16 bytes, world row
SPDSEL   EQU  $20C0;Speed 0-2, Elderly=0
LENSEL   EQU  $20C1;Length 0-2, Adder=0
STEPS    EQU  $20C2;Frames per step
LATEN    EQU  $20C3;Late window frames
OPENAT   EQU  $20C4;Length that opens
MENUN    EQU  $20C5;Menu screen 0-4
STACK    EQU  $20C6;2 bytes, SP from MON3
JOYOLD   EQU  $20C8;Menu stick bits seen
JOYWT    EQU  $20C9;Menu stick settling
JOYDLY   EQU  10   ;Frames to settle
FOCUS    EQU  $20CA;0 Speed, 1 Length lit
STORYN   EQU  $20CB;Story top line 0-5
STORYT   EQU  $20CC;2 bytes, frames left
PEAKLEN  EQU  $20CE;Longest this game
VISIT    EQU  $20D0;17 bytes, 1=visited
PLATEN   EQU  $20E1;Plates pressed, 0-4
PLATEUP  EQU  $20E2;4 bytes, 1=pressed
FIXI     EQU  $20E6;Room 16 item eaten
FIXEAT   EQU  $20E7;13 bytes, 1=eaten
NROOMS   EQU  17   ;Rooms, with room 16
NPLATES  EQU  4    ;Pressure plates
DOORRM   EQU  15   ;Golden Shrine
DOORPOS  EQU  $3C  ;Its door: (4,7)
SECRM    EQU  16   ;Fountain of Youth
NFIX     EQU  13   ;12 red + golden
NRED     EQU  12   ;Red, back on a death
GOLDI    EQU  12   ;Golden: the last
GOLDCOL  EQU  3    ;Golden: yellow
STORYSC  EQU  1    ;Menu: story screen
SETSCR   EQU  4    ;Menu: settings
NSCR     EQU  5    ;Menu screens
STLAST   EQU  5    ;Story: 9 lines - 4
EXITRM   EQU  3    ;King Tut's Tomb
EXITCOL  EQU  3    ;Yellow: red+green
EXITX    EQU  7    ;East outer wall
EXITY    EQU  2    ;Top of 3 yellow
;SETMAP copies the room's walls and
;decorations into MAPRAM and DECRAM,
;so a pressed plate (its purple bit
;cleared) and the unlocked secret
;door (its wall bit cleared, its
;purple bit set) can change.
;The old VISIT bytes at $2030 now
;hold those copies; VISIT moved to
;$20D0 to make room for room 16.
;A position is one byte: y*8 + x.
;BUF and RBUF start on a $100
;boundary, so the same index in L
;can switch page with H.
;
  ORG  $4000
;
%INCLUDE "SNINIT.INC"
%INCLUDE "SNMOVE.INC"
%INCLUDE "SNDRAW.INC"
%INCLUDE "SNMAP.INC"
%INCLUDE "SNEXIT.INC"
%INCLUDE "SNEND.INC"
%INCLUDE "SNMENU.INC"
%INCLUDE "SNTEXT.INC"
%INCLUDE "SNROOMS.INC"
