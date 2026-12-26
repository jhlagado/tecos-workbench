;=====================================
;MAP DATA. Edit this block when you
;change the tomb. The maps were drawn
;in Mark's 8x8_RGB_Pixel_Data_Maker
;spreadsheet. Pictures use # for a
;blue wall, Y for a yellow wall, E
;for an exit dot, . for a floor and
;P for a purple floor motif
;(decoration only: walkable, not
;deadly, beetles may sit on it,
;except on the 4 pressure plates).
;Keep doorways lined up, the outer
;edge solid, and the Stairway start
;strip clear of walls. The exit is in
;EXITRM, three dots at (EXITX,
;EXITY) to (EXITX, EXITY+2); the
;middle one is the opening. EXITRM,
;EXITX and EXITY are set with the
;other EQUs at the top of the file.
;=====================================
;
;NAMES: 17 names, 20 characters
;each plus a 0, for the LCD.
;=====================================
NAMES:
  DB   "Entrance Stairway   ",0
  DB   "Pillared Hall       ",0
  DB   "Sacred Temple       ",0
  DB   "King Tut's Tomb     ",0
  DB   "Descending Corridor ",0
  DB   "Eye of Ra           ",0
  DB   "Annexe              ",0
  DB   "Offering Chamber    ",0
  DB   "Water Well          ",0
  DB   "Trapped Corridor    ",0
  DB   "Burial Chamber      ",0
  DB   "Treasury            ",0
  DB   "Painted Gallery     ",0
  DB   "Throne Room         ",0
  DB   "Hall of Judgement   ",0
  DB   "Golden Shrine       ",0
  DB   "Fountain of Youth   ",0
;
;PLATES: the 4 pressure plates, the
;room then the pos (y*8 + x). Each is
;a purple motif in DECOS too. The
;4th pressed, in any order, unlocks
;the door at DOORPOS in DOORRM.
PLATES:
  DB   2,$34       ;Sacred Temple (4,6)
  DB   5,$1C       ;Eye of Ra (4,3)
  DB   13,$0C      ;Throne Room (4,1)
  DB   15,$0C      ;Golden Shrine (4,1)
;
;FIXTAB: the Fountain of Youth's 13
;items, pos then colour: 12 red
;beetles in Mark's places, then the
;golden scarab (number GOLDI).
FIXTAB:
  DB   $11,BTLCOL  ;(1,2)
  DB   $16,BTLCOL  ;(6,2)
  DB   $19,BTLCOL  ;(1,3)
  DB   $1E,BTLCOL  ;(6,3)
  DB   $21,BTLCOL  ;(1,4)
  DB   $26,BTLCOL  ;(6,4)
  DB   $29,BTLCOL  ;(1,5)
  DB   $2E,BTLCOL  ;(6,5)
  DB   $32,BTLCOL  ;(2,6)
  DB   $33,BTLCOL  ;(3,6)
  DB   $34,BTLCOL  ;(4,6)
  DB   $35,BTLCOL  ;(5,6)
  DB   $23,GOLDCOL ;(3,4) golden
;
;=====================================
;ROOMS: 17 maps, 8 bytes each, room 0
;first, laid out as a fixed 4x4 tomb,
;then room 16 below room 15, reached
;only by the secret door.
;A 1 bit is a wall, bit 7 = left.
;The outer edge is solid. The three
;exit dots on the east wall of room
;3 are walls too. Doorways line up
;with the matching edge of the next
;room. The Entrance Stairway has
;only one way out, east to room 1.
;=====================================
ROOMS:
;--- Room 0 Entrance Stairway
;one way out, to the east
  DB   $FF         ;########
  DB   $C3         ;##....##
  DB   $81         ;#..PP..#
  DB   $80         ;#.P..P..
  DB   $80         ;#.P.P...
  DB   $80         ;#.P.....
  DB   $C3         ;##.PPP##
  DB   $FF         ;########

;--- Room 1 Pillared Hall
;pillars, three doors
  DB   $FF         ;########
  DB   $81         ;#......#
  DB   $98         ;#..##...
  DB   $18         ;...##...
  DB   $00         ;........
  DB   $18         ;...##...
  DB   $99         ;#..##..#
  DB   $81         ;#......#

;--- Room 2 Sacred Temple
;an ankh, two doors
  DB   $FF         ;########
  DB   $C3         ;##..P.##
  DB   $01         ;...P.P.#
  DB   $01         ;...P.P.#
  DB   $01         ;....P..#
  DB   $01         ;...PPP.#
  DB   $81         ;#...P..#
  DB   $9F         ;#..#####

;--- Room 3 King Tut's Tomb
;the exit, a sarcophagus
  DB   $FF         ;########
  DB   $81         ;#.PPP..#
  DB   $91         ;#.PYP..E
  DB   $91         ;#.PYP..E
  DB   $91         ;#.PYP..E
  DB   $81         ;#.PPP..#
  DB   $81         ;#......#
  DB   $BD         ;#.####.#

;--- Room 4 Descending Corridor
;a long hall, two doors
  DB   $FF         ;########
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $97         ;#..#.###
  DB   $90         ;#..#....
  DB   $9F         ;#..#####

;--- Room 5 Eye of Ra
;the Eye of Ra, three doors
  DB   $81         ;#......#
  DB   $81         ;#..PPP.#
  DB   $80         ;#.P...P.
  DB   $80         ;#PP.P.PP
  DB   $80         ;#.P...P.
  DB   $81         ;#..PPP.#
  DB   $01         ;.......#
  DB   $FF         ;########

;--- Room 6 Annexe
;three doors, motifs
  DB   $9F         ;#..#####
  DB   $81         ;#......#
  DB   $01         ;.....PP#
  DB   $01         ;.......#
  DB   $01         ;.....PP#
  DB   $81         ;#......#
  DB   $81         ;#PP..PP#
  DB   $81         ;#......#

;--- Room 7 Offering Chamber
;north and south halls
  DB   $BD         ;#.####.#
  DB   $81         ;#P....P#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#P....P#
  DB   $C3         ;##....##

;--- Room 8 Water Well
;a well, three doors, a trap pocket
  DB   $9F         ;#..#####
  DB   $80         ;#.......
  DB   $80         ;#.......
  DB   $81         ;#..PP..#
  DB   $81         ;#..PP..#
  DB   $83         ;#.....##
  DB   $82         ;#.....#.
  DB   $C3         ;##....##

;--- Room 9 Trapped Corridor
;a dead-end bay, two doors, a trap
  DB   $FF         ;########
  DB   $01         ;.......#
  DB   $01         ;.......#
  DB   $F9         ;#####..#
  DB   $89         ;#...#..#
  DB   $80         ;#.......
  DB   $00         ;........
  DB   $FF         ;########

;--- Room 10 Burial Chamber
;four doors, motifs
  DB   $81         ;#PP..PP#
  DB   $81         ;#......#
  DB   $81         ;#PP..PP#
  DB   $80         ;#.......
  DB   $81         ;#PP..PP#
  DB   $01         ;.......#
  DB   $01         ;.......#
  DB   $F9         ;#####..#

;--- Room 11 Treasury
;yellow walls, a chequer
  DB   $C3         ;YYP.P.YY
  DB   $81         ;YP.P.P.Y
  DB   $81         ;Y.P.P.PY
  DB   $01         ;.P.P.P.Y
  DB   $81         ;Y.P.P.PY
  DB   $81         ;YP.P.P.Y
  DB   $81         ;Y.P.P.PY
  DB   $FF         ;YYYYYYYY

;--- Room 12 Painted Gallery
;yellow and blue walls
  DB   $C3         ;Y#....#Y
  DB   $81         ;#......#
  DB   $A0         ;Y.#.....
  DB   $80         ;#.......
  DB   $A0         ;Y.#.....
  DB   $95         ;#..#.#.Y
  DB   $81         ;Y......#
  DB   $FF         ;#Y#Y#Y#Y

;--- Room 13 Throne Room
;a throne, two doors
  DB   $FF         ;########
  DB   $81         ;#..PPP.#
  DB   $01         ;...P.P.#
  DB   $01         ;.......#
  DB   $01         ;.......#
  DB   $80         ;#.......
  DB   $80         ;#.......
  DB   $FF         ;########

;--- Room 14 Hall of Judgement
;the scales, three doors
  DB   $F9         ;#####..#
  DB   $81         ;#......#
  DB   $BD         ;#.####.#
  DB   $80         ;#.......
  DB   $80         ;#.......
  DB   $3D         ;..####.#
  DB   $01         ;.......#
  DB   $FF         ;########

;--- Room 15 Golden Shrine
;a gold shrine, two doors
  DB   $FF         ;########
  DB   $81         ;#...P..#
  DB   $81         ;#..P.P.#
  DB   $01         ;....P..#
  DB   $3D         ;..YYYY.#
  DB   $A5         ;#.Y..Y.#
  DB   $81         ;#......#
  DB   $FF         ;########
;The door square (4,7) is a wall
;until all 4 plates are pressed,
;then purple floor (SECRET).
;--- Room 16 Fountain of Youth
;the secret room, one door (up)
  DB   $F7         ;####.###
  DB   $C3         ;##....##
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $81         ;#......#
  DB   $C3         ;##....##
  DB   $FF         ;########


;=====================================
;DECOS: 17 decoration maps, 8 bytes
;each, same order as ROOMS. A 1 bit
;on a floor square is a purple
;motif. A 1 bit on a wall square
;paints that wall yellow (King
;Tut's Tomb, the Treasury, the
;Painted Gallery and the gold walls
;of the Golden Shrine). Rooms with
;neither are all 0.
;=====================================
DECOS:
;--- Room 0 Entrance Stairway
;########
;##....##
;#..PP..#
;#.P..P..
;#.P.P...
;#.P.....
;##.PPP##
;########
  DB   $00,$00,$18,$24,$28,$20,$1C,$00
;--- Room 1 Pillared Hall
  DB   $00,$00,$00,$00,$00,$00,$00,$00
;--- Room 2 Sacred Temple
;########
;##..P.##
;...P.P.#
;...P.P.#
;....P..#
;...PPP.#
;#...P..#
;#..#####
  DB   $00,$08,$14,$14,$08,$1C,$08,$00
;--- Room 3 King Tut's Tomb
;########
;#.PPP..#
;#.PYP..E
;#.PYP..E
;#.PYP..E
;#.PPP..#
;#......#
;#.####.#
  DB   $00,$38,$38,$38,$38,$38,$00,$00
;--- Room 4 Descending Corridor
  DB   $00,$00,$00,$00,$00,$00,$00,$00
;--- Room 5 Eye of Ra
;#......#
;#..PPP.#
;#.P...P.
;#PP.P.PP
;#.P...P.
;#..PPP.#
;.......#
;########
  DB   $00,$1C,$22,$6B,$22,$1C,$00,$00
;--- Room 6 Annexe
;#..#####
;#......#
;.....PP#
;.......#
;.....PP#
;#......#
;#PP..PP#
;#......#
  DB   $00,$00,$06,$00,$06,$00,$66,$00
;--- Room 7 Offering Chamber
;#.####.#
;#P....P#
;#......#
;#......#
;#......#
;#......#
;#P....P#
;##....##
  DB   $00,$42,$00,$00,$00,$00,$42,$00
;--- Room 8 Water Well
;#..#####
;#.......
;#.......
;#..PP..#
;#..PP..#
;#.....##
;#.....#.
;##....##
  DB   $00,$00,$00,$18,$18,$00,$00,$00
;--- Room 9 Trapped Corridor
  DB   $00,$00,$00,$00,$00,$00,$00,$00
;--- Room 10 Burial Chamber
;#PP..PP#
;#......#
;#PP..PP#
;#.......
;#PP..PP#
;.......#
;.......#
;#####..#
  DB   $66,$00,$66,$00,$66,$00,$00,$00
;--- Room 11 Treasury
;YYP.P.YY
;YP.P.P.Y
;Y.P.P.PY
;.P.P.P.Y
;Y.P.P.PY
;YP.P.P.Y
;Y.P.P.PY
;YYYYYYYY
  DB   $EB,$D5,$AB,$55,$AB,$D5,$AB,$FF
;--- Room 12 Painted Gallery
;Y#....#Y
;#......#
;Y.#.....
;#.......
;Y.#.....
;#..#.#.Y
;Y......#
;#Y#Y#Y#Y
  DB   $81,$00,$80,$00,$80,$01,$80,$55
;--- Room 13 Throne Room
;########
;#..PPP.#
;...P.P.#
;.......#
;.......#
;#.......
;#.......
;########
  DB   $00,$1C,$14,$00,$00,$00,$00,$00
;--- Room 14 Hall of Judgement
  DB   $00,$00,$00,$00,$00,$00,$00,$00
;--- Room 15 Golden Shrine
;########
;#...P..#
;#..P.P.#
;....P..#
;..YYYY.#
;#.Y..Y.#
;#......#
;########
  DB   $00,$08,$14,$08,$3C,$24,$00,$00
;--- Room 16 Fountain of Youth
  DB   $00,$00,$00,$00,$00,$00,$00,$00
