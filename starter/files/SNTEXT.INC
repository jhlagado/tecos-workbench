;=====================================
;MENU DATA. Most texts are 20
;characters plus a 0, one LCD line.
;SCREENS: the title, keys and 7-seg
;screens, 4 lines each. STORY: 9
;lines, shown 4 at a time.
;=====================================
SPDTAB:
  DB   $80,$60,$40 ;Frames per step
LENTAB:
  DB   16,24,30    ;Length that opens
;Names: 8 characters (spaces after)
;plus a 0.
SPDNAM:
  DB   "ELDERLY ",0
  DB   "MIDLIFE ",0
  DB   "YOUTHFUL",0
LENNAM:
  DB   "ADDER   ",0
  DB   "PYTHON  ",0
  DB   "ANACONDA",0
;The settings screen. "Speed: " and
;"Length: " are short: the name is
;written straight after them.
SPDTXT:
  DB   "Speed: ",0
SPDHINT:
  DB   "Faster scores more. ",0
LENTXT:
  DB   "Length: ",0
LENHINT:
  DB   "Longer is harder.   ",0
;Play, line 4. The number goes in
;columns 16-17.
REQLN:
  DB   " Beetles Reqd:      ",0
EXITLN:
  DB   " The exit is open!  ",0
;Play, line 2: blank, or a message.
BLANKLN:
  DB   "                    ",0
PAUSELN:
  DB   " PAUSED: move to go ",0
CLICKLN:
  DB   "Something clicked...",0
DOORLN:
  DB   "Hidden door unlocked",0
LIFELN:
  DB   "  An extra life!    ",0
SCREENS:
;0 the title
  DB   "Tutankhamen's Snake ",0
  DB   "  for the TEC-1G    ",0
  DB   " with the RGB 8x8   ",0
  DB   "back:[AD]  [GO]:next",0
;1 the keys
  DB   "Keypad:     [6]     ",0
  DB   "        [1] [2] [3] ",0
  DB   "Matrix:   Arrows    ",0
  DB   "Joystick: Fire=[GO] ",0
;2 the 7-seg display
  DB   "7segs: SCORE : LIVES",0
  DB   "  [AD] pauses play  ",0
  DB   " To set difficulty, ",0
  DB   " use movement keys. ",0
;The story, one long screen.
STORY:
  DB   "A small snake fled  ",0
  DB   "its enemies and fell",0
  DB   "into King Tut's tomb",0
  DB   "Eat sacred scarabs  ",0
  DB   "to grow long enough ",0
  DB   "to open the exit.   ",0
  DB   "Every wall is poison",0
  DB   "and the Eye of Ra is",0
  DB   "watching. Good luck!",0
;
;=====================================
;CUT-SCENES for SCENE (made from the
;pictures in the comments).
;=====================================
;PLATANI: the plate scene, side on.
;Blue floor with a purple plate
;level in it, a hollow below. The
;snake slides in from the left, a
;column a picture, and the plate
;sinks into the hollow with a
;click. The snake moves on, the
;plate pops back up with a click
;and the snake goes on again.
;About 2.6 s. Pictures use
;. black, B blue, M purple, G green,
;W white, Y yellow.
PLATANI:
;1 the snake comes
;........
;........
;........
;.W......
;G.......
;........
;BBBMMMBB
;BBB...BB
  DB   70,0        ;Hold, no sound
  DB   $00,$00,$00,$40,$00,$00,$1C,$00
  DB   $00,$00,$00,$40,$80,$00,$00,$00
  DB   $00,$00,$00,$40,$00,$00,$FF,$E3
;2 sliding in
;........
;........
;........
;..W.....
;.G......
;G.......
;BBBMMMBB
;BBB...BB
  DB   70,0        ;Hold, no sound
  DB   $00,$00,$00,$20,$00,$00,$1C,$00
  DB   $00,$00,$00,$20,$40,$80,$00,$00
  DB   $00,$00,$00,$20,$00,$00,$FF,$E3
;3 nearly there
;........
;........
;........
;...W....
;G.G.....
;.G......
;BBBMMMBB
;BBB...BB
  DB   70,0        ;Hold, no sound
  DB   $00,$00,$00,$10,$00,$00,$1C,$00
  DB   $00,$00,$00,$10,$A0,$40,$00,$00
  DB   $00,$00,$00,$10,$00,$00,$FF,$E3
;4 reaching it
;........
;........
;........
;....W...
;.G.G....
;G.G.....
;BBBMMMBB
;BBB...BB
  DB   70,0        ;Hold, no sound
  DB   $00,$00,$00,$08,$00,$00,$1C,$00
  DB   $00,$00,$00,$08,$50,$A0,$00,$00
  DB   $00,$00,$00,$08,$00,$00,$FF,$E3
;5 on the plate
;........
;........
;........
;.....W..
;G.G.G...
;.G.G....
;BBBMMMBB
;BBB...BB
  DB   60,0        ;Hold, no sound
  DB   $00,$00,$00,$04,$00,$00,$1C,$00
  DB   $00,$00,$00,$04,$A8,$50,$00,$00
  DB   $00,$00,$00,$04,$00,$00,$FF,$E3
;6 it sinks: click!
;........
;........
;........
;.....W..
;G.G.G...
;.G.G....
;BBB...BB
;BBBMMMBB
  DB   70,1        ;Hold, click
  DB   $00,$00,$00,$04,$00,$00,$00,$1C
  DB   $00,$00,$00,$04,$A8,$50,$00,$00
  DB   $00,$00,$00,$04,$00,$00,$E3,$FF
;7 moving on
;........
;........
;........
;......W.
;.G.G.G..
;..G.G...
;BBB...BB
;BBBMMMBB
  DB   70,0        ;Hold, no sound
  DB   $00,$00,$00,$02,$00,$00,$00,$1C
  DB   $00,$00,$00,$02,$54,$28,$00,$00
  DB   $00,$00,$00,$02,$00,$00,$E3,$FF
;8 it pops up: click
;........
;........
;........
;......W.
;.G.G.G..
;..G.G...
;BBBMMMBB
;BBB...BB
  DB   70,1        ;Hold, click
  DB   $00,$00,$00,$02,$00,$00,$1C,$00
  DB   $00,$00,$00,$02,$54,$28,$00,$00
  DB   $00,$00,$00,$02,$00,$00,$FF,$E3
;9 and away
;........
;........
;........
;.......W
;..G.G.G.
;...G.G..
;BBBMMMBB
;BBB...BB
  DB   200,0       ;Hold, no sound
  DB   $00,$00,$00,$01,$00,$00,$1C,$00
  DB   $00,$00,$00,$01,$2A,$14,$00,$00
  DB   $00,$00,$00,$01,$00,$00,$FF,$E3
  DB   0           ;End
;
;DOORSCN: the door scene, after the
;fourth plate. The secret door in
;its yellow frame: 4 blue squares
;turn purple, with the rumble. The
;door is unlocked. The last picture
;is held twice (250 is the most one
;hold can be). About 2.2 s.
DOORSCN:
;1 locked
;BBBBBBMB
;BBBBBMBM
;BBBBBBMB
;YYYYYYYY
;YYBBBBYY
;YYBBBBYY
;YYBBBBYY
;........
  DB   250,0       ;Hold, no sound
  DB   $02,$05,$02,$FF,$C3,$C3,$C3,$00
  DB   $00,$00,$00,$FF,$C3,$C3,$C3,$00
  DB   $FF,$FF,$FF,$00,$3C,$3C,$3C,$00
;2 unlocked: rumble
;BBBBBBMB
;BBBBBMBM
;BBBBBBMB
;YYYYYYYY
;YYBBBBYY
;YYBMMBYY
;YYBMMBYY
;........
  DB   250,2       ;Hold, rumble
  DB   $02,$05,$02,$FF,$C3,$DB,$DB,$00
  DB   $00,$00,$00,$FF,$C3,$C3,$C3,$00
  DB   $FF,$FF,$FF,$00,$3C,$3C,$3C,$00
;3 held a little longer
;BBBBBBMB
;BBBBBMBM
;BBBBBBMB
;YYYYYYYY
;YYBBBBYY
;YYBMMBYY
;YYBMMBYY
;........
  DB   140,0       ;Hold, no sound
  DB   $02,$05,$02,$FF,$C3,$DB,$DB,$00
  DB   $00,$00,$00,$FF,$C3,$C3,$C3,$00
  DB   $FF,$FF,$FF,$00,$3C,$3C,$3C,$00
  DB   0           ;End
;
;FONT: the 5x8 dots of each capital
;letter in the setting names, copied
;from the LCD's own character ROM.
;One letter, then 8 rows, top first;
;bit 4 is the left dot. The last
;entry, a space, is blank.
FONT:
  DB   "A",$0E,$11,$11,$11,$1F,$11,$11,$00
  DB   "C",$0E,$11,$10,$10,$10,$11,$0E,$00
  DB   "D",$1C,$12,$11,$11,$11,$12,$1C,$00
  DB   "E",$1F,$10,$10,$1E,$10,$10,$1F,$00
  DB   "F",$1F,$10,$10,$1E,$10,$10,$10,$00
  DB   "H",$11,$11,$11,$1F,$11,$11,$11,$00
  DB   "I",$0E,$04,$04,$04,$04,$04,$0E,$00
  DB   "L",$10,$10,$10,$10,$10,$10,$1F,$00
  DB   "M",$11,$1B,$15,$15,$11,$11,$11,$00
  DB   "N",$11,$11,$19,$15,$13,$11,$11,$00
  DB   "O",$0E,$11,$11,$11,$11,$11,$0E,$00
  DB   "P",$1E,$11,$11,$1E,$10,$10,$10,$00
  DB   "R",$1E,$11,$11,$1E,$14,$12,$11,$00
  DB   "T",$1F,$04,$04,$04,$04,$04,$04,$00
  DB   "U",$11,$11,$11,$11,$11,$11,$0E,$00
  DB   "Y",$11,$11,$11,$0A,$04,$04,$04,$00
  DB   " ",$00,$00,$00,$00,$00,$00,$00,$00
;
