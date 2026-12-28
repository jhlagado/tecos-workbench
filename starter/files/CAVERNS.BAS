10 REM CAVERNS - John Hardy (c) 1982-83. Microbee edition copyright 1983.
20 REM Dreamcards. GNU GPL release 2019;
21 REM see CAVERNS.TXT and repository
22 REM LICENSE.
30 REM Original prose:
31 REM github.com/jhlagado/caverns
32 REM src/protected/caverns.basic.
40 REM Origins: ZX81; VIC-20 port with
41 REM Ken Stone; Microbee MicroWorld
42 REM BASIC.
50 REM Recovery: Microbee Software
51 REM Preservation Project; Alan
52 REM Laughton (ChickenMan).
60 REM Author-approved Tecos rewrite.
61 REM The archival listing is
62 REM unchanged.
70 REM Insert experimental lines between
71 REM these ten-step line numbers.
80 REM State: rm room, ob objects, db
81 REM drawbridge, ht hatch, sh shaft,
82 REM td door.
90 REM State: cr crypt, cl crystal glow,
91 REM ft fatigue, tu turns, rp tied
92 REM rope, gt gate.
100 REM hb and jf retain reserved CVB2
101 REM checkpoint fields. Integers use
102 REM %.
110 DIM ob%(24),ex%(216),il%(48),ad$(24),no$(24),di$(3),ve$(26),sv%(63),fc%(17)
120 DEF CALL bd=5: fc%(0)=17152
121 fc%(1)=22081: fc%(2)=21061
122 fc%(3)=21326: fc%(4)=21280
123 fc%(5)=22081
130 GOSUB 800
140 CLS
150 GOSUB 860
160 PRINT "DREAMCARDS presents..."
170 PRINT "CAVERNS by John Hardy (c) 1982-83":PRINT "GNU General Public License, 2019":ft%=0:tu%=0
180 PRINT "Bring treasure home for double points. Take the compass!"
181 PRINT "Type HELP for commands. See CAVERNS.TXT for the story."
190 REM Apply view-time crystal events
191 REM before rendering; rendering
192 REM changes no world state.
200 GOSUB 950
210 GOSUB 1030
220 GOSUB 1450
230 IF cm$=" help " THEN GOSUB 470: GOTO 220
240 IF cm$=" save " THEN GOSUB 530: GOTO 220
250 IF cm$=" restore " OR cm$=" load " THEN GOSUB 600: IF sv%(0)<>0 THEN 770 ELSE GOTO 220
260 GOSUB 1560
270 IF vb%=21 THEN 200
280 IF vb%=23 THEN GOSUB 2760: PRINT "Your score is";sc%;" out of 126.": GOTO 220
290 IF vb%=22 THEN GOSUB 1370: GOTO 200
300 IF vb%=24 THEN 380
310 REM rs is the result; tc is turn
311 REM cost. Clarifications are free.
320 rs%=0: tc%=0: ac%=0: GOSUB 1670
330 IF rs%=0 THEN tc%=1: rs%=2: GOSUB 920: IF fo%=5 THEN GOSUB 2240 ELSE GOSUB 1890
340 GOSUB 900
350 IF rs%=3 THEN 380
360 IF rs%=1 THEN 220
370 GOTO 200
380 GOSUB 2760
390 PRINT
391 PRINT "You have a score of";sc%;" out of a possible 126 points in";tu%;" moves."
392 GOSUB 2800
393 PRINT "Another adventure?"
400 IF sv%(0)<>0 THEN PRINT "Type RESTORE to return to your saved game."
410 GOSUB 1530
420 IF cm$=" n " THEN END
430 IF cm$=" y " THEN 140
440 IF cm$=" help " THEN GOSUB 470: GOTO 410
450 IF cm$=" restore " OR cm$=" load " THEN GOSUB 600: IF sv%(0)<>0 THEN 770
460 GOTO 410
470 PRINT "N/S/E/W, UP/DOWN, LOOK, INVENTORY (I), SCORE, QUIT."
480 PRINT "TAKE or DROP an item. Try USE KEY or ATTACK TROLL WITH SWORD."
490 PRINT "SAVE writes one game. RESTORE (or LOAD) returns to it."
500 RETURN
510 REM Save room, mutable world state
511 REM and the current view.
520 REM The checkpoint is one CP/M
521 REM record. Word 37 identifies the
522 REM format.
530 sv%(0)=rm%: sv%(1)=db%: sv%(2)=ht%
531 sv%(3)=sh%: sv%(4)=td%: sv%(5)=cr%
540 sv%(6)=rp%: sv%(7)=gt%: sv%(8)=cl%
541 sv%(9)=ft%: sv%(10)=tu%: sv%(11)=vs%
542 sv%(12)=ce%
550 FOR ix%=1 TO 24
551 sv%(ix%+12)=ob%(ix%): NEXT ix%
560 sv%(37)=17233
570 GOSUB 670: sv%(63)=sm%: md%=21
571 GOSUB 710
580 IF ok%=0 THEN PRINT "Game saved.": RETURN
590 PRINT "Save failed.": RETURN
600 md%=20: GOSUB 710: GOSUB 670
610 IF ok%<>0 OR sm%<>sv%(63) OR sv%(37)<>17233 OR sv%(0)<1 OR sv%(0)>54 THEN sv%(0)=0: PRINT "No valid saved game.": RETURN
620 rm%=sv%(0): db%=sv%(1): ht%=sv%(2)
621 sh%=sv%(3): td%=sv%(4): cr%=sv%(5)
630 rp%=sv%(6): gt%=sv%(7): cl%=sv%(8)
631 ft%=sv%(9): tu%=sv%(10): vs%=sv%(11)
632 ce%=sv%(12)
640 FOR ix%=1 TO 24
641 ob%(ix%)=sv%(ix%+12): NEXT ix%
650 PRINT "Game restored.": RETURN
660 REM The checked record: word 63
661 REM holds the sum of its first 126
662 REM bytes.
670 sm%=0: FOR ix%=0 TO 62: wd%=sv%(ix%)
671 by%=wd% AND 255: sm%=sm%+by%
672 by%=wd%\256: by%=by% AND 255
673 sm%=sm%+by%: NEXT ix%: RETURN
680 REM CAVERNS.SAV as one record
681 REM through the BDOS at 0005h: md%
682 REM 20 reads it, 21 writes it.
690 REM Its FCB, set at the start: drive
691 REM 0, then CAVERNS SAV as six
692 REM words, low byte first.
700 REM Each use clears the extent, S2
701 REM and the current record.
710 fc%(6)=0: fc%(7)=0: fc%(16)=0
711 CALL bd,c=26,de=sv%(): bf%=15
712 GOSUB 760
720 IF ok%=255 AND md%=21 THEN bf%=22: GOSUB 760
730 IF ok%<>255 THEN bf%=md%: GOSUB 760: tr%=ok%: bf%=16: GOSUB 760: ok%=tr%
740 IF ok%=0 AND md%=21 THEN bf%=48: GOSUB 760
750 RETURN
760 CALL bd,c=bf%,de=fc%(): ok%=REG("A")
761 RETURN
770 GOSUB 1030
780 GOTO 220
790 REM Immutable il: starts and values.
791 REM Counted prose lines fit the
792 REM 80-column display.
800 RESTORE: FOR ix%=1 TO 54: READ dc%
801 FOR iy%=1 TO dc%: READ ds$: NEXT iy%
802 NEXT ix%
810 FOR ix%=1 TO 216: READ ex%(ix%)
811 NEXT ix%
820 FOR ix%=1 TO 24
821 READ ad$(ix%),no$(ix%): NEXT ix%
830 FOR ix%=1 TO 48: READ il%(ix%)
831 NEXT ix%
840 FOR ix%=0 TO 3: READ di$(ix%)
841 NEXT ix%
850 FOR ix%=1 TO 26: READ ve$(ix%)
851 NEXT ix%: RETURN
860 hb%=11: db%=128: ht%=0: sh%=0: td%=0
861 cr%=0: jf%=0: rp%=0: gt%=0
870 FOR ix%=1 TO 24: ob%(ix%)=il%(ix%)
871 NEXT ix%
880 RANDOMIZE
890 rm%=1: cl%=1: fo%=0: it%=0: ft%=0
891 RETURN
900 IF tc%=1 THEN IF tu%<32767 THEN tu%=tu%+1
910 RETURN
920 FOR fo%=1 TO 6
921 IF ob%(fo%)=rm% THEN RETURN
930 NEXT fo%: fo%=0: RETURN
940 REM The crystal clock is checked
941 REM only where the player could see.
950 vs%=1: ce%=0
960 IF rm%<18 THEN 1000
970 IF cl%<>1 THEN vs%=0: RETURN
980 IF ob%(21)=rm% THEN 1000
990 IF ob%(21)<>-1 THEN vs%=0: RETURN
1000 IF cl%=1 THEN IF tu%=201 THEN ce%=1
1010 IF cl%=0 OR tu%<230 THEN RETURN
1020 cl%=0: ce%=2: RETURN
1030 PRINT
1040 IF vs%=0 THEN PRINT "It's very dark, too dark to see anything... I'm scared!": GOTO 1220
1050 RESTORE: FOR ix%=1 TO rm%: READ dc%
1051 FOR iy%=1 TO dc%: READ ds$
1052 IF ix%=rm% THEN PRINT ds$
1060 NEXT iy%: NEXT ix%
1070 IF rm%=20 THEN GOSUB 1280
1080 IF rm%=28 OR rm%=35 THEN IF rp%=1 THEN PRINT "The rope hangs from the stone rail to the temple floor."
1090 IF rm%=35 THEN IF gt% THEN PRINT "The gate to the north stands open." ELSE PRINT "To the north is a locked gate."
1100 IF rm%=37 THEN IF cr% THEN PRINT "The stone seal in the eastern wall stands open." ELSE PRINT "The stones are marked V, A, R and D."
1110 IF rm%=38 THEN IF sh% THEN PRINT "An open ventilation shaft leads east." ELSE PRINT "A rusty grille covers the ventilation shaft."
1120 IF rm%=48 THEN IF db%=128 THEN PRINT "A raised drawbridge keeps you from crossing to the castle." ELSE PRINT "A mighty golden drawbridge spans the waters."
1130 IF rm%=14 THEN IF ob%(4)=0 THEN PRINT "You can also see the bloody corpse of an enormous dragon."
1140 IF ce%=1 THEN PRINT "The crystal's glow is fading."
1150 IF ce%=2 THEN PRINT "The crystal has gone dark."
1160 qt%=0
1170 FOR li%=7 TO 24
1180 IF ob%(li%)<>rm% THEN 1210
1190 IF qt%=0 THEN PRINT "You can also see..."
1200 qt%=1: GOSUB 1310
1210 NEXT li%
1220 qt%=0: FOR li%=1 TO 6
1221 IF ob%(li%)=rm% THEN GOSUB 1330: IF li%<>1 AND li%<>4 AND li%<>6 THEN qt%=qt%+1
1230 NEXT li%: IF qt%=0 THEN 1270
1240 PRINT "Nearby there lurks..."
1250 FOR li%=1 TO 6
1251 IF ob%(li%)=rm% THEN IF li%<>1 AND li%<>4 AND li%<>6 THEN GOSUB 1310
1260 NEXT li%
1270 PRINT: RETURN
1280 IF td% THEN PRINT "An open doorway leads east into the treasure room.": RETURN
1290 PRINT "A formidable oak door bound with iron is locked from the inside."
1300 PRINT "I wonder if even an explosive would open it."
1301 RETURN
1310 IF li%=21 AND cl%=0 THEN PRINT "a dark crystal.": RETURN
1320 PRINT "a";ad$(li%);LEFT$(no$(li%),LEN(no$(li%))-1);"."
1321 RETURN
1330 IF li%=1 THEN PRINT "Before you in a swirling mist stands an evil wizard with his hand held outwards. 'Thou shalt not pass!' he cries.": RETURN
1340 IF li%=4 THEN PRINT "An enormous green dragon guards the cave entrance. Its eyes flicker open and it leaps up, breathing jets of fire.": RETURN
1350 IF li%=6 THEN PRINT "From around the corner trots an old and gnarled dwarf carrying a lantern. 'My job is to protect these stone steps!' he says and lunges at you with his dagger."
1360 RETURN
1370 PRINT "You are carrying ";: qt%=0
1380 FOR li%=7 TO 24
1390 IF ob%(li%)<>-1 THEN 1420
1400 IF qt%=0 THEN PRINT
1410 qt%=1: GOSUB 1310
1420 NEXT li%
1430 IF qt%=0 THEN PRINT "nothing."
1440 RETURN
1450 GOSUB 1530
1460 IF cm$=" n " THEN cm$=" north "
1470 IF cm$=" s " THEN cm$=" south "
1480 IF cm$=" w " THEN cm$=" west "
1490 IF cm$=" e " THEN cm$=" east "
1500 IF cm$=" i " THEN cm$=" list "
1510 RETURN
1520 REM Normalise once; whole words and
1521 REM alias precedence match the
1522 REM qualified game.
1530 INPUT cm$
1531 IF cm$="" THEN 1530 ELSE cm$=" "+cm$+" "
1540 FOR ix%=1 TO LEN(cm$)
1541 cc%=ASC(MID$(cm$,ix%,1))
1542 IF cc%>64 THEN IF cc%<91 THEN cm$=LEFT$(cm$,ix%-1)+CHR$(cc%+32)+MID$(cm$,ix%+1)
1550 NEXT ix%: RETURN
1560 FOR it%=7 TO 24: wd$=no$(it%)
1561 GOSUB 1630: IF mp%>0 THEN 1590
1570 NEXT it%: it%=0
1580 IF it%=0 THEN wd$=" grill ": GOSUB 1630: IF mp%>0 THEN it%=24
1590 FOR vb%=1 TO 26: wd$=ve$(vb%)
1591 GOSUB 1630: IF mp%>0 THEN 1610
1600 NEXT vb%: vb%=0: RETURN
1610 IF vb%=10 THEN vb%=9 ELSE IF vb%>24 THEN vb%=22
1620 RETURN
1630 mp%=0
1631 FOR si%=1 TO LEN(cm$)-LEN(wd$)+1
1640 IF MID$(cm$,si%,LEN(wd$))=wd$ THEN mp%=si%: RETURN
1650 NEXT si%: RETURN
1660 REM Validate free clarifications;
1661 REM complete rope/hatch actions
1662 REM return a turn cost.
1670 IF vb%=9 THEN IF it%<>20 THEN PRINT "With what weapon?": rs%=1: RETURN
1680 IF vb%=17 THEN 1750 ELSE IF vb%=18 THEN 1800
1690 IF rm%=28 THEN IF vb%=14 THEN 1820
1700 IF rm%=35 THEN IF vb%=13 THEN 1840
1710 IF vb%=8 AND rm%=43 THEN wd$=" hatch ": GOSUB 1630: IF mp%>0 THEN 1860
1720 IF ob%(24)=-1 THEN IF rm%=38 OR rm%=39 THEN rs%=1: wd$=" east ": IF rm%=39 THEN wd$=" west "
1730 IF rs%=1 THEN GOSUB 1630: IF mp%>0 THEN PRINT "The grille is too large to fit through the shaft. You must leave it here.": RETURN ELSE rs%=0
1740 RETURN
1750 rs%=1
1751 IF rm%<>28 THEN PRINT "There is no suitable rail here.": RETURN
1760 IF it%<>22 THEN PRINT "Tie what?": RETURN
1770 wd$=" rail ": GOSUB 1630
1771 IF mp%=0 THEN PRINT "Tie it to what?": RETURN
1780 IF ob%(22)<>-1 THEN PRINT "You must be carrying the rope.": RETURN
1790 ob%(22)=28: rp%=1
1791 PRINT "You tie the rope securely to the stone rail. It reaches the temple floor."
1792 GOTO 1870
1800 rs%=1
1801 IF rm%<>28 OR rp%=0 THEN PRINT "There is no secured rope here.": RETURN
1810 rp%=0
1811 PRINT "You untie the rope from the stone rail."
1812 GOTO 1870
1820 rs%=1
1821 IF rp%=0 THEN PRINT "You must tie the rope to the rail before climbing down.": RETURN
1830 rm%=35: ft%=0
1831 PRINT "You climb down to the temple floor."
1832 GOTO 1870
1840 rs%=1
1841 IF rp%=0 THEN PRINT "There is no secured rope above you.": RETURN
1850 rm%=28: ft%=0
1851 PRINT "You climb up to the balcony."
1852 GOTO 1870
1860 ht%=43
1861 PRINT "You lift the latch and open the service hatch."
1870 tc%=1: rs%=2: RETURN
1880 REM Dispatch has no jumps into the
1881 REM input loop; every action
1882 REM returns one result.
1890 IF vb%>18 THEN 1990 ELSE IF vb%=0 THEN 1970
1900 IF vb%=9 THEN ac%=3: GOTO 2260
1910 IF vb%<5 THEN ac%=vb%: IF ac%>3 THEN ac%=3
1920 IF vb%<5 THEN 2260 ELSE IF fo%>0 THEN 2250
1930 IF vb%<7 THEN PRINT "Nothing happens!"
1940 IF vb%>6 THEN IF vb%<13 THEN PRINT "Please tell me how."
1950 IF vb%>12 THEN PRINT "I can't!"
1960 PRINT: rs%=1: RETURN
1970 FOR cn%=0 TO 3: wd$=di$(cn%)
1971 GOSUB 1630: IF mp%>0 THEN 2020
1980 NEXT cn%
1990 IF vb%=20 THEN 2200
2000 IF vb%=19 THEN 2220
2010 GOTO 2260
2020 IF fo%>0 THEN 2250
2030 IF ob%(8)=-1 THEN 2050 ELSE IF ob%(8)=rm% THEN 2050
2040 PRINT "Without the compass, I lose my bearings!"
2041 cn%=INT(RND(1)*4)
2050 ei%=rm%*4+cn%-3: nx%=ex%(ei%)
2051 GOSUB 2130
2060 IF rm%=35 THEN IF nx%=37 AND gt%=0 THEN PRINT "The gate is locked.": rs%=1: RETURN
2070 IF rm%=43 THEN IF nx%=38 AND ht%=0 THEN PRINT "The service hatch is latched shut.": rs%=1: RETURN
2080 IF rm%=49 THEN IF nx%=50 OR nx%=48 THEN db%=49
2090 IF nx%=0 THEN PRINT "You can't go that way."
2100 IF nx%=128 THEN PRINT "You stumble and fall into the crater and smash yourself to a pulp on the rocks below.": rs%=3: RETURN
2110 IF nx%>0 THEN rm%=nx%: ft%=0
2120 RETURN
2130 IF nx%=-1 THEN nx%=hb%: RETURN
2140 IF nx%=-2 THEN nx%=td%: RETURN
2150 IF nx%=-3 THEN nx%=cr%: RETURN
2160 IF nx%=-4 THEN nx%=ht%: RETURN
2170 IF nx%=-5 THEN nx%=sh%: RETURN
2180 IF nx%=-6 THEN IF db%=128 THEN nx%=0: RETURN ELSE nx%=db%: RETURN
2190 RETURN
2200 IF fo%>0 THEN 2250
2210 ft%=0
2211 PRINT "Suddenly a magic wind carries you to another place..."
2212 rm%=16: RETURN
2220 IF rm%<>37 THEN PRINT "Nothing happens here.": RETURN
2230 PRINT "The eastern wall of the crypt slides open."
2231 cr%=38: RETURN
2240 PRINT "The giant bat picks you up and carries you to its colony."
2241 rm%=33: ft%=0: ob%(5)=0: RETURN
2250 PRINT "You have been killed by ";
2251 li%=fo%: GOSUB 1310: rs%=3: RETURN
2260 IF ac%<>0 THEN 2290
2270 ac%=3: wd$=" get ": GOSUB 1630
2271 IF mp%>0 THEN ac%=1: GOTO 2290
2280 wd$=" drop ": GOSUB 1630
2281 IF mp%>0 THEN ac%=2
2290 IF it%<1 THEN IF fo%>0 THEN 2250 ELSE PRINT "eh?": RETURN
2300 IF ob%(it%)=-1 THEN 2320
2310 IF ob%(it%)=rm% THEN 2320 ELSE IF fo%>0 THEN 2250 ELSE PRINT "Not here.": RETURN
2320 IF fo%=0 THEN 2350
2330 IF ac%=3 THEN IF it%=20 THEN IF ob%(20)=-1 THEN 2440
2340 GOTO 2250
2350 IF ac%=1 THEN 2360 ELSE IF ac%=2 THEN 2430 ELSE GOTO 2440
2360 cn%=0: FOR ix%=7 TO 24
2361 IF ob%(ix%)=-1 THEN cn%=cn%+1
2370 NEXT ix%
2371 IF cn%>10 THEN PRINT "You are carrying too many objects.": RETURN
2380 ob%(it%)=-1: IF it%=24 THEN sh%=39
2390 IF it%=22 THEN rp%=0
2400 PRINT "You take ";: li%=it%
2401 GOSUB 1310: PRINT
2410 IF it%=9 THEN 2720
2420 RETURN
2430 ob%(it%)=rm%: PRINT "You drop ";
2431 li%=it%: GOSUB 1310: PRINT: RETURN
2440 IF it%=9 THEN 2650
2450 IF it%<19 THEN 2480 ELSE IF it%>22 THEN 2480
2460 IF ob%(it%)<>-1 THEN IF ob%(it%)<>rm% THEN PRINT "Where? I can't see it.": RETURN
2470 ON it%-18 GOTO 2490,2510,2480,2740
2480 PRINT "How am I supposed to use it?"
2481 RETURN
2490 IF rm%<>2 THEN IF rm%<>35 THEN PRINT "It won't open!": RETURN
2500 PRINT "You opened the door."
2501 IF rm%=2 THEN rm%=1: GOSUB 2870: RETURN ELSE gt%=1: rm%=37: RETURN
2510 IF fo%=0 THEN PRINT "But there's nothing to kill...": RETURN
2520 IF ob%(20)<>-1 THEN PRINT "You aren't carrying that.": RETURN
2530 ft%=ft%+1
2531 IF RND(1)*7+15>ft% THEN 2550
2540 PRINT "You swing with your sword but miss and the creature smashes your skull."
2541 rs%=3: RETURN
2550 IF RND(1)<.38 THEN 2620
2560 li%=INT(RND(1)*4)
2561 IF fo%=5 THEN 2240
2570 IF li%=0 THEN PRINT "You attack but the creature moves aside."
2580 IF li%=1 THEN PRINT "The creature deflects your blow."
2590 IF li%=2 THEN PRINT "The foe is stunned but quickly regains its balance."
2600 IF li%=3 THEN IF fo%=4 THEN PRINT "You miss and the dragon breathes fire at you." ELSE PRINT "You miss and the creature strikes back."
2610 RETURN
2620 PRINT "The sword strikes home and your foe dies."
2621 ob%(fo%)=0
2630 IF fo%<>4 THEN PRINT "Suddenly a black cloud descends and the corpse vaporises into nothing."
2640 fo%=0: ft%=0: RETURN
2650 wd$=no$(21): GOSUB 1630
2651 IF mp%=0 THEN 2720
2660 IF ob%(21)<>-1 THEN PRINT "You need to carry the crystal.": RETURN
2670 IF rm%<>20 THEN PRINT "The seal glints briefly. Nothing else happens.": RETURN
2680 PRINT "A thread of blue light leaps from the crystal. The flask cracks."
2690 PRINT "Pale fire races along the iron bands. The oak groans and bursts inwards."
2700 PRINT "Beyond the smoke a passage leads east."
2710 td%=19: ob%(9)=0: RETURN
2720 PRINT "The flask holds enchanted powder."
2730 PRINT "Its seal reads: 'Use with the crystal. Stand well back.'"
2731 RETURN
2740 rs%=1
2741 IF rm%=28 THEN PRINT "The stone rail looks strong enough to hold the rope." ELSE PRINT "There is nowhere to fasten the rope here."
2750 RETURN
2760 sc%=0: FOR ix%=7 TO 17
2770 qt%=il%(ix%+24)
2771 IF ob%(ix%)=-1 THEN IF rm%=1 THEN sc%=sc%+qt%*2 ELSE sc%=sc%+qt%
2780 IF ob%(ix%)=1 THEN sc%=sc%+qt%*2
2790 NEXT ix%: RETURN
2800 PRINT "This gives you an adventurer's ranking of:"
2810 IF sc%<20 THEN PRINT "Hopeless beginner": RETURN
2820 IF sc%<50 THEN PRINT "Experienced loser": RETURN
2830 IF sc%<100 THEN PRINT "Average Viking": RETURN
2840 IF sc%<126 THEN PRINT "Excellent... but you've left something behind!": RETURN
2850 IF sc%=126 THEN PRINT "Perfectionist and genius!!"
2860 RETURN
2870 PRINT "Welcome home!"
2880 FOR ix%=7 TO 17
2881 IF ix%<>8 THEN IF ix%<>9 THEN IF ob%(ix%)=-1 THEN ob%(ix%)=1
2890 NEXT ix%: GOSUB 2760
2891 PRINT "Your score is";sc%;" out of 126."
2892 GOSUB 2800
2900 IF sc%=126 THEN PRINT "For a moment the little bark hut feels like a king's hall."
2910 IF sc%=126 THEN PRINT "The lost treasures of Svartalfheim gleam before you. Your quest is complete!"
2920 PRINT "QUIT to finish, or leave to seek more treasure."
2921 RETURN
2930 END
2940 DATA 2
2941 DATA "You are in a darkened room inside a small bark hut. A door leads north to a"
2950 DATA "forest clearing."
2960 DATA 2
2961 DATA "You are in a forest clearing before a small windowless bark hut. The door to"
2970 DATA "the south is locked. A forest lies west and a field of clovers opens east."
2980 DATA 3
2981 DATA "You are deep in a dark forest. In the distance a mighty river glints through"
2990 DATA "the trees. A path leads east to the clearing by the hut and west towards a"
2991 DATA "river cliff."
3000 DATA 2
3001 DATA "You stand in a field of four-leafed clovers. The clearing by the hut lies west"
3010 DATA "and the slopes of Mount Ymir rise to the east."
3020 DATA 2
3021 DATA "The forest opens onto a cliff above a wide glacial river. A foot-beaten path"
3030 DATA "leads south to the riverbank. A forest path leads east."
3040 DATA 2
3041 DATA "You stand at the rocky edge of the mighty river Gioll. A path forks east and"
3050 DATA "west while another climbs north to a cliff."
3060 DATA 3
3061 DATA "You stand on the slippery rim of an enormous crater. Clouds of water vapour"
3070 DATA "rise high into the air as the Gioll pours into it. West is a fatal drop. A safe"
3071 DATA "path leads east."
3080 DATA 2
3081 DATA "The path ends here. You are on a rocky outcrop fifteen feet above the river. A"
3090 DATA "tiny string bridge spans the water to the south-east."
3100 DATA 3
3101 DATA "You are on the lower slopes of Mount Ymir. The forest stretches far away to the"
3110 DATA "west. Arctic winds blow fiercely. It is very cold! A path leads west to a field"
3111 DATA "of clovers and another descends south towards the bridge."
3120 DATA 2
3121 DATA "You stand on a rocky precipice high above the Gioll. Mount Ymir rises to the"
3130 DATA "north. A flimsy string bridge spans the river to the south."
3140 DATA 2
3141 DATA "You are halfway across a creaking bridge. It sways violently above the river!"
3150 DATA "Hold tight and follow it either north or south."
3160 DATA 3
3161 DATA "You stand on the southern bank of the mighty river. A string bridge leads"
3170 DATA "north. An oak forest lies west and a path follows the bank east to a cliff"
3171 DATA "face."
3180 DATA 2
3181 DATA "You stand on a rock in a mighty oak forest. Thousands of poisonous mushrooms"
3190 DATA "surround you. A path leads east to a bridge landing and south to a clearing."
3200 DATA 3
3201 DATA "You are in a forest clearing. An ancient basalt rock formation towers above"
3210 DATA "you. A VERY interesting cave opens to the south... A path leads north into the"
3211 DATA "oak forest."
3220 DATA 2
3221 DATA "You are on a shelf against a cliff face overlooking the river. A path leads"
3230 DATA "west to a string bridge landing."
3240 DATA 3
3241 DATA "You are just inside a cave. Sunlight pours in, lighting paths east and south. I"
3250 DATA "don't mind saying I'm a bit scared! North leads outside. You will need a light"
3251 DATA "to venture deeper."
3260 DATA 2
3261 DATA "This passage appears to be a dead end. An earlier explorer scratched a message"
3270 DATA "on the wall: 'Find the Sacred Key of Thialfi'. The cave entrance lies west."
3280 DATA 2
3281 DATA "You are in a dark cavern. Daylight filters in from a cave entrance to the"
3290 DATA "north. A passage leads west into what appears to be an old torture chamber."
3300 DATA 3
3301 DATA "You are in the legendary treasure room of the black elves of Svartalfheim."
3310 DATA "Every red-blooded Viking dreams of entering this sacred room! A doorway leads"
3311 DATA "west."
3320 DATA 1
3321 DATA "You stand before a doorway. A passage leads south to a cavern."
3330 DATA 3
3331 DATA "You are deep in a dark cavern. A passage leads north to an oak doorway. A"
3340 DATA "draught comes from a corridor to the east. A long tunnel stretches south into"
3341 DATA "darkness."
3350 DATA 2
3351 DATA "You are in a corridor. A faint breeze stirs the stale air. A passage leads west"
3360 DATA "to a dark cavern and a doorway to the south opens into a torture chamber."
3370 DATA 4
3371 DATA "This was once a torture chamber. Instruments of inhuman agony, coagulated blood"
3380 DATA "on the walls and mangled bones on the floor make me think some would-be"
3381 DATA "adventurers croaked it here! A corridor leads north. A cavern near the cave"
3390 DATA "entrance lies east."
3400 DATA 2
3401 DATA "You stand in a long tunnel bored through the rock. It runs north to a cavern"
3410 DATA "and south to a large round chamber."
3420 DATA 2
3421 DATA "You are in a small silent side cave. Its only passage leads west to a large"
3430 DATA "round chamber."
3440 DATA 5
3441 DATA "You are in a large round room. The walls are painted a mystical dark purple. A"
3450 DATA "big chalk star marks the centre of the floor. This is a hidden chamber of the"
3451 DATA "infamous monks of Loki. Norse folk believe them to be gods. A long tunnel leads"
3460 DATA "north. A passage leads south to a river ledge. A passage west leads towards bat"
3461 DATA "caves. A small side cave opens east."
3470 DATA 2
3471 DATA "You stand on a narrow ledge high above a subterranean river. To the east is a"
3480 DATA "balcony overlooking a huge cavern. A passage leads north to a round chamber."
3490 DATA 4
3491 DATA "You are on a balcony overlooking a huge cavern converted into a temple to Loki."
3500 DATA "Loki, the god of fire, came to Svartalfheim after Odin banished him. Here he"
3501 DATA "waits for the 'End Of All Things'. A sturdy stone rail borders the balcony"
3510 DATA "above the temple floor. A passage leads west to a river ledge."
3520 DATA 3
3521 DATA "You are in a dark cavern where passages meet. A draught stirs the air. A round"
3530 DATA "chamber lies east and a bat colony lies south. A forked stone pillar marks a"
3531 DATA "passage west."
3540 DATA 2
3541 DATA "You are beside a forked stone pillar in a dark cavern. A junction lies east and"
3550 DATA "a passage leads west to a pale limestone chamber."
3560 DATA 2
3561 DATA "Water drips from the roof of this low passage. It leads north to a pale"
3570 DATA "limestone chamber and east to another chamber."
3580 DATA 2
3581 DATA "The pale limestone walls of a dark cavern catch the light. A passage leads east"
3590 DATA "to a forked stone pillar and a low dripping passage turns south."
3600 DATA 4
3601 DATA "You are in the heart of a giant bat colony. Hundreds of bats hang from the"
3610 DATA "ceiling. Centuries of droppings cover the floor. Careful where you step!"
3611 DATA "Incidentally, the smell is indescribable. A junction lies north and a passage"
3620 DATA "leads west to another chamber."
3630 DATA 2
3631 DATA "You are deep in a dark cavern. Passages lead east towards roosting bats and"
3640 DATA "west into a low dripping passage."
3650 DATA 2
3651 DATA "You are in the temple. On the wall is a giant statue of Loki carved out of the"
3660 DATA "living rock itself! A balcony stands high overhead."
3670 DATA 2
3671 DATA "You are deep in a dark cavern below the temple. A narrow shaft opens to the"
3680 DATA "north. A passage leads east towards the sound of an underground river."
3690 DATA 3
3691 DATA "You stand in an old musty crypt where hundreds of Loki's devotees were laid to"
3700 DATA "rest. The air reeks of decay. Four stones in the eastern wall name its keeper."
3701 DATA "A gate leads south to the temple."
3710 DATA 3
3711 DATA "You are in a tiny cell. A passage leads west to a crypt. A ventilation shaft"
3720 DATA "pierces the eastern wall. A service hatch lies to the north with its latch on"
3721 DATA "the drain side."
3730 DATA 2
3731 DATA "You are deep in a dark cavern beside a ventilation shaft. The shaft leads west"
3740 DATA "to a cell and a passage leads south into a lower cavern."
3750 DATA 3
3751 DATA "You stand on a ledge high above a subterranean river. Water pours through a"
3760 DATA "hole in the roof to the north. A path leads north to the waterfall and south to"
3761 DATA "a river bend. A cavern lies west. East is a sheer drop."
3770 DATA 2
3771 DATA "Somehow you have found your way into the drains of this entire cavern network!"
3780 DATA "A straight drain leads west to a freezing conduit and east towards a junction."
3790 DATA 2
3791 DATA "You are in a straight drain. It leads west towards a conduit and east to a"
3800 DATA "junction."
3810 DATA 3
3811 DATA "You stand at a drain junction. A winding passage leads north towards a"
3820 DATA "pearl-white chamber. A branch runs east. A drain leads west towards a conduit."
3821 DATA "The cell's service hatch lies south with its latch on this side."
3830 DATA 2
3831 DATA "You are in a blind branch of the cavern drains. The only way out is west"
3840 DATA "towards a junction."
3850 DATA 3
3851 DATA "You stand beside an enormous waterfall fed by the river Gioll on the surface."
3860 DATA "Stone steps climb north beside the falling water. A ledge lies south. There is"
3861 DATA "no safe footing to the east."
3870 DATA 2
3871 DATA "Your light catches pearl-white walls in a dark cavern. Stone steps lie west. A"
3880 DATA "winding passage leads south to a drain junction below."
3890 DATA 2
3891 DATA "You stand at the top of a stone staircase. Steps descend south towards the roar"
3900 DATA "of the waterfall. A pearl-white chamber lies east."
3910 DATA 3
3911 DATA "You stand on a narrow crumbling ledge at a bend in the river. Across the water"
3920 DATA "to the east is a magic castle. Don't ask me why it is magic... I just know it"
3921 DATA "is! A path leads north to another ledge."
3930 DATA 2
3931 DATA "You stand on a mighty golden drawbridge above the river. Beyond it is a magic"
3940 DATA "castle! A river ledge lies west and the courtyard lies east."
3950 DATA 4
3951 DATA "You are in the courtyard of a magic castle. WOW! This castle is really"
3960 DATA "something! On the wall is inscribed 'hzb tzozi'. A drawbridge lies west and a"
3961 DATA "doorway leads east to a store-room. An escape tunnel leads south to a"
3970 DATA "riverbank."
3980 DATA 2
3981 DATA "You are in the store-room of this really super castle. A doorway leads west"
3990 DATA "into the courtyard."
4000 DATA 3
4001 DATA "You are on the eastern bank of an underground river. A small tunnel leads north"
4010 DATA "through the cliff face into a castle. A wooden bridge crosses the river to the"
4011 DATA "west."
4020 DATA 2
4021 DATA "A small wooden bridge crosses an underground river to the east. A narrow"
4030 DATA "service path leads north towards a conduit."
4040 DATA 3
4041 DATA "You are in a conduit draining into the river. The water comes up to your knees"
4050 DATA "and is freezing cold. A narrow service path leads south to a wooden bridge."
4051 DATA "Drains continue east into the cavern network."
4060 DATA 2,0,0,0,0,0,3,4,0,0,5,2,0,0,2
4061 DATA 9,0,6,0,3,5,0,7,8,0,0,128
4070 DATA 6,0,0,6,0,0,10,4,0,9,11,0,0,10
4071 DATA 12,0,0,11,0,13,15,0,14,0,12,13
4072 DATA 16
4080 DATA 0,0,0,0,12,0,14,18,0,17,0,0,16
4081 DATA 0,16,0,23,0,0,0,20,0,0,21,0,-2
4082 DATA 20
4090 DATA 24,0,22,0,23,21,0,22,0,0,18,21
4091 DATA 26,0,0,0,0,26,0,24,27,29,25,26
4092 DATA 0,0,28
4100 DATA 0,0,27,0,0,33,30,26,0,0,32,29
4101 DATA 32,0,0,34,0,31,0,30,29,0,34,0
4102 DATA 0,0,31
4110 DATA 33,37,0,0,0,39,0,0,40,0,35,0
4111 DATA -3,-4,0,37,-5,0,36,38,0,45,48
4112 DATA 36,0,0,0
4120 DATA 54,42,0,0,41,43,46,38,42,44,0
4121 DATA 0,43,0,47,40,0,0,0,43,47,0,0
4122 DATA 45,0,46,40
4130 DATA 0,0,-6,0,0,48,50,0,52,49,51,0
4131 DATA 0,50,0,50,0,53,0,54,0,0,52,0
4132 DATA 53,0,41
4140 DATA "n evil"," wizard "," fiery"
4141 DATA " demon ","n axe-wielding"
4142 DATA " troll "," fire-breathing"
4143 DATA " dragon "," giant"," bat "
4150 DATA "n old and gnarled"," dwarf "
4151 DATA " gold"," coin "
4152 DATA " useful-looking"," compass "
4153 DATA " sealed"," flask "
4154 DATA " blood-red"," ruby "
4160 DATA " sparkling"," diamond "
4161 DATA " moon-like"," pearl "
4162 DATA "n interesting"," stone "
4163 DATA " diamond-studded"," ring "
4164 DATA " magic"," pendant "
4170 DATA " most holy"," grail "
4171 DATA " mirror-like"," shield "
4172 DATA " nondescript black"," box "
4173 DATA "n old and rusty"," key "
4174 DATA " double-bladed"," sword "
4180 DATA " small glowing"," crystal "
4181 DATA " thin and tatty"," rope "
4182 DATA " red house"," brick "
4183 DATA " rusty ventilation"
4184 DATA " grille "
4190 DATA 36,19,10,14,17,47,8,1,51,45,22
4191 DATA 46,54,19,19,19,19,0,34,7,16,15
4192 DATA 24,38
4200 DATA 0,0,0,0,0,0,1,2,3,4,5,6,7,8,9
4201 DATA 10,11,0,0,0,0,0,0,0
4210 DATA " north "," south "," west "
4211 DATA " east "
4220 DATA " take "," put "," using "
4221 DATA " with "," cut "," break "
4222 DATA " unlock "," open "," kill "
4223 DATA " attack "
4230 DATA " light "," burn "," up "
4231 DATA " down "," jump "," swim "
4232 DATA " tie "," untie "," vard "
4233 DATA " galar "
4240 DATA " look "," list "," score "
4241 DATA " quit "," inventory "
4242 DATA " invent "
