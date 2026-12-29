' CAVERNS - John Hardy (c) 1982-83.
' Microbee edition copyright 1983.
' Dreamcards. GNU GPL release 2019;
' see CAVERNS.TXT and repository
' LICENSE.
' Original prose:
' github.com/jhlagado/caverns
' src/protected/caverns.basic.
' Origins: ZX81; VIC-20 port with
' Ken Stone; Microbee MicroWorld
' BASIC.
' Recovery: Microbee Software
' Preservation Project; Alan
' Laughton (ChickenMan).
' Author-approved Tecos rewrite.
' The archival listing is
' unchanged.
' The descriptions of the rooms
' are in CAVERND1.TXT to
' CAVERND3.TXT.
  dim Place%(24),Exits%(216)
  dim Initial%(48),Adjective$(24)
  dim Noun$(24),Direction$(3)
  dim Verbs$(26),Saved%(63),Fcb%(17)
  def call Bdos=5
  Fcb%(0)=17152
  Fcb%(1)=22081
  Fcb%(2)=21061
  Fcb%(3)=21326
  Fcb%(4)=21280
  Fcb%(5)=22081
  gosub ReadWorld
NewGame:
  cls
  gosub ResetWorld
  print "DREAMCARDS presents..."
  print "CAVERNS by John Hardy (c) ";
  print "1982-83"
  print "GNU General Public License, ";
  print "2019"
  Fatigue%=0
  Turns%=0
  print "Bring treasure home for ";
  print "double points. Take the ";
  print "compass!"
  print "Type HELP for commands. See ";
  print "CAVERNS.TXT for the story."
' Apply view-time crystal events
' before rendering; rendering
' changes no world state.
ViewRoom:
  gosub CheckLight
  gosub ShowRoom
Prompt:
  gosub ReadCommand
  if Order$=" help " then HelpMenu
  if Order$=" save " then SaveNow
  if Order$=" restore " then Reload
  if Order$=" load " then Reload
  gosub ParseCommand
  if Verb%=21 then ViewRoom
  if Verb%=23 then ShowScore
  if Verb%=22 then ShowPack
  if Verb%=24 then GameOver
' Only completed actions
' cost a turn.
  Result%=0
  TurnCost%=0
  Action%=0
  gosub CheckAction
  if Result%<>0 then FinishTurn
  TurnCost%=1
  Result%=2
  gosub FindFoe
  if Foe%=5 then BatAttack
  gosub Act
  goto FinishTurn
BatAttack:
  gosub Captured
FinishTurn:
  gosub CountTurn
  if Result%=3 then GameOver
  if Result%=1 then Prompt
  goto ViewRoom
HelpMenu:
  gosub Help
  goto Prompt
SaveNow:
  gosub SaveGame
  goto Prompt
Reload:
  gosub LoadGame
  if Saved%(0)<>0 then ShowRestored
  goto Prompt
ShowScore:
  gosub ScoreGame
  print "Your score is";Points%;
  print " out of 126."
  goto Prompt
ShowPack:
  gosub Inventory
  goto ViewRoom
GameOver:
  gosub ScoreGame
  print
  print "You have a score of";Points%;
  print " out of a possible 126 ";
  print "points in";Turns%;" moves."
  gosub RankPlayer
  print "Another adventure?"
  if Saved%(0)=0 then PlayAgain
  print "Type RESTORE to return to ";
  print "your saved game."
PlayAgain:
  gosub ReadInput
  if Order$=" n " then end
  if Order$=" y " then NewGame
  if Order$=" help " then gosub Help
  if Order$=" restore " then ReloadGame
  if Order$<>" load " then PlayAgain
ReloadGame:
  gosub LoadGame
  if Saved%(0)<>0 then ShowRestored
  goto PlayAgain
Help:
  print "N/S/E/W, UP/DOWN, LOOK, ";
  print "INVENTORY (I), SCORE, QUIT."
  print "TAKE or DROP an item. Try ";
  print "USE KEY or ATTACK TROLL WITH ";
  print "SWORD."
  print "SAVE writes one game. ";
  print "RESTORE (or LOAD) returns to ";
  print "it."
  return
' Save room, mutable world state
' and the current view.
' The checkpoint is one CP/M
' record. Word 37 identifies the
' format.
SaveGame:
  Saved%(0)=Room%
  Saved%(1)=Bridge%
  Saved%(2)=Hatch%
  Saved%(3)=Shaft%
  Saved%(4)=OakDoor%
  Saved%(5)=Crypt%
  Saved%(6)=RopeTied%
  Saved%(7)=Gate%
  Saved%(8)=Glow%
  Saved%(9)=Fatigue%
  Saved%(10)=Turns%
  Saved%(11)=Visible%
  Saved%(12)=Warning%
  for Idx%=1 to 24
  Saved%(Idx%+12)=Place%(Idx%)
  next Idx%
  Saved%(37)=17233
  gosub SumRecord
  Saved%(63)=Sum%
  Mode%=21
  gosub TransferSave
  if Status%<>0 then SaveFailed
  print "Game saved."
  return
SaveFailed:
  print "Save failed."
  return
BadSave:
  Saved%(0)=0
  print "No valid saved game."
  return
LoadGame:
  Mode%=20
  gosub TransferSave
  gosub SumRecord
  if Status%<>0 then BadSave
  if Sum%<>Saved%(63) then BadSave
  if Saved%(37)<>17233 then BadSave
  if Saved%(0)<1 then BadSave
  if Saved%(0)>54 then BadSave
  Room%=Saved%(0)
  Bridge%=Saved%(1)
  Hatch%=Saved%(2)
  Shaft%=Saved%(3)
  OakDoor%=Saved%(4)
  Crypt%=Saved%(5)
  RopeTied%=Saved%(6)
  Gate%=Saved%(7)
  Glow%=Saved%(8)
  Fatigue%=Saved%(9)
  Turns%=Saved%(10)
  Visible%=Saved%(11)
  Warning%=Saved%(12)
  for Idx%=1 to 24
  Place%(Idx%)=Saved%(Idx%+12)
  next Idx%
  print "Game restored."
  return
' The checked record: word 63
' holds the sum of its first 126
' bytes.
SumRecord:
  Sum%=0
  for Idx%=0 to 62
  RecordWord%=Saved%(Idx%)
  Octet%=RecordWord% and 255
  Sum%=Sum%+Octet%
  Octet%=RecordWord%\256
  Octet%=Octet% and 255
  Sum%=Sum%+Octet%
  next Idx%
  return
' CAVERNS.SAV as one record
' through the BDOS at 0005h: Mode%
' 20 reads it, 21 writes it.
' Its FCB, set at the start: drive
' 0, then CAVERNS SAV as six
' words, low byte first.
' Each use clears the extent, S2
' and the current record.
TransferSave:
  Fcb%(6)=0
  Fcb%(7)=0
  Fcb%(16)=0
  call Bdos,c=26,de=Saved%()
  FunctionId%=15
  gosub CallBdos
  if Status%<>255 then Transfer
  if Mode%<>21 then return
  FunctionId%=22
  gosub CallBdos
Transfer:
  if Status%=255 then return
  FunctionId%=Mode%
  gosub CallBdos
  Transfer%=Status%
  FunctionId%=16
  gosub CallBdos
  Status%=Transfer%
  if Status%<>0 then return
  if Mode%<>21 then return
  FunctionId%=48
  gosub CallBdos
  return
CallBdos:
  call Bdos,c=FunctionId%,de=Fcb%()
  Status%=reg("A")
  return
ShowRestored:
  gosub ShowRoom
  goto Prompt
' Initial: starts and values.
' Counted prose lines fit the
' 80-column display.
ReadWorld:
  restore
  for Idx%=1 to 216
  read Exits%(Idx%)
  next Idx%
  for Idx%=1 to 24
  read Adjective$(Idx%),Noun$(Idx%)
  next Idx%
  for Idx%=1 to 48
  read Initial%(Idx%)
  next Idx%
  for Idx%=0 to 3
  read Direction$(Idx%)
  next Idx%
  for Idx%=1 to 26
  read Verbs$(Idx%)
  next Idx%
  return
ResetWorld:
  HiddenExit%=11
  Bridge%=128
  Hatch%=0
  Shaft%=0
  OakDoor%=0
  Crypt%=0
  Reserved%=0
  RopeTied%=0
  Gate%=0
  for Idx%=1 to 24
  Place%(Idx%)=Initial%(Idx%)
  next Idx%
  randomize
  Room%=1
  Glow%=1
  Foe%=0
  Item%=0
  Fatigue%=0
  return
CountTurn:
  if TurnCost%<>1 then return
  if Turns%<32767 then Turns%=Turns%+1
  return
FindFoe:
  for Foe%=1 to 6
  if Place%(Foe%)=Room% then return
  next Foe%
  Foe%=0
  return
' The crystal clock is checked
' only where the player could see.
CheckLight:
  Visible%=1
  Warning%=0
  if Room%<18 then Crystal
  if Glow%<>1 then Visible%=0: return
  if Place%(21)=Room% then Crystal
  if Place%(21)=-1 then Crystal
  Visible%=0
  return
Crystal:
  if Glow%<>1 then return
  if Turns%=201 then Warning%=1
  if Glow%=0 or Turns%<230 then return
  Glow%=0
  Warning%=2
  return
ShowRoom:
  print
  if Visible% then ReadRoom
  print "It's very dark, too dark to ";
  print "see anything... I'm scared!"
  goto ShowFoes
' The file is missing, short
' or on a card that cannot be
' read. The game goes on.
ReadRoom:
  Opened%=0
  FileNo%=(Room%-1)\18
  Text$="CAVERND"+chr$(49+FileNo%)
  Text$=Text$+".TXT"
  on error goto FileError
  open 1,Text$,"R"
  Opened%=1
  for Idx%=FileNo%*18+1 to Room%
  input#1,Lines%
  for LineNo%=1 to Lines%
  input#1,Text$
  if Idx%=Room% then print Text$
  next LineNo%
  next Idx%
  close 1
  on error goto 0
  goto RoomDetails
FileError:
  if Opened% then close 1
  print "Cannot read CAVERND";
  print chr$(49+FileNo%);".TXT, ";
  print "which describes this room."
  resume RoomDetails
RoomDetails:
  if Room%=20 then gosub ShowDoor
  if RopeTied%<>1 then CheckGate
  if Room%=28 then ShowRail
  if Room%<>35 then CheckGate
ShowRail:
  print "The rope hangs from the ";
  print "stone rail to the temple ";
  print "floor."
CheckGate:
  if Room%<>35 then CheckSeal
  if Gate%=0 then AltGate
  print "The gate to the north stands ";
  print "open."
  goto LightMessage
AltGate:
  print "To the north is a locked gate."
  goto LightMessage
CheckSeal:
  if Room%<>37 then CheckGrille
  if Crypt%=0 then AltSeal
  print "The stone seal in the ";
  print "eastern wall stands open."
  goto LightMessage
AltSeal:
  print "The stones are marked V, A, ";
  print "R and D."
  goto LightMessage
CheckGrille:
  if Room%<>38 then CheckBridge
  if Shaft%=0 then AltGrille
  print "An open ventilation shaft ";
  print "leads east."
  goto LightMessage
AltGrille:
  print "A rusty grille covers the ";
  print "ventilation shaft."
  goto LightMessage
CheckBridge:
  if Room%<>48 then CheckDragon
  if Bridge%<>128 then AltBridge
  print "A raised drawbridge keeps ";
  print "you from crossing to the ";
  print "castle."
  goto LightMessage
AltBridge:
  print "A mighty golden drawbridge ";
  print "spans the waters."
  goto LightMessage
CheckDragon:
  if Room%<>14 then LightMessage
  if Place%(4)<>0 then LightMessage
  print "You can also see the bloody ";
  print "corpse of an enormous dragon."
LightMessage:
  if Warning%<>1 then CheckDark
  print "The crystal's glow is fading."
CheckDark:
  if Warning%<>2 then ListObjects
  print "The crystal has gone dark."
ListObjects:
  Qty%=0
  for Obj%=7 to 24
  if Place%(Obj%)<>Room% then NextObject
  if Qty% then ListItem
  print "You can also see..."
ListItem:
  Qty%=1
  gosub ShowObject
NextObject:
  next Obj%
ShowFoes:
  Qty%=0
  for Obj%=1 to 6
  if Place%(Obj%)<>Room% then NextGuard
  gosub ShowGuard
  if Obj%=1 then NextGuard
  if Obj%=4 then NextGuard
  if Obj%=6 then NextGuard
  Qty%=Qty%+1
NextGuard:
  next Obj%
  if Qty%=0 then EndView
  print "Nearby there lurks..."
  for Obj%=1 to 6
  if Place%(Obj%)<>Room% then NextFoe
  if Obj%=1 then NextFoe
  if Obj%=4 then NextFoe
  if Obj%=6 then NextFoe
  gosub ShowObject
NextFoe:
  next Obj%
EndView:
  print
  return
ShowDoor:
  if OakDoor%=0 then LockedDoor
  print "An open doorway leads east ";
  print "into the treasure room."
  return
LockedDoor:
  print "A formidable oak door bound ";
  print "with iron is locked from the ";
  print "inside."
  print "I wonder if even an ";
  print "explosive would open it."
  return
ShowObject:
  if Obj%<>21 then NameItem
  if Glow% then NameItem
  print "a dark crystal."
  return
NameItem:
  print "a";Adjective$(Obj%);
  Size%=len(Noun$(Obj%))-1
  print left$(Noun$(Obj%),Size%);"."
  return
ShowGuard:
  if Obj%<>1 then Dragon
  print "Before you in a swirling ";
  print "mist stands an evil wizard ";
  print "with his hand held outwards. ";
  print "'Thou shalt not pass!' he ";
  print "cries."
  return
Dragon:
  if Obj%<>4 then Dwarf
  print "An enormous green dragon ";
  print "guards the cave entrance. ";
  print "Its eyes flicker open and it ";
  print "leaps up, breathing jets of ";
  print "fire."
  return
Dwarf:
  if Obj%<>6 then GuardDone
  print "From around the corner trots ";
  print "an old and gnarled dwarf ";
  print "carrying a lantern. 'My job ";
  print "is to protect these stone ";
  print "steps!' he says and lunges ";
  print "at you with his dagger."
GuardDone:
  return
Inventory:
  print "You are carrying ";
  Qty%=0
  for Obj%=7 to 24
  if Place%(Obj%)<>-1 then NextHeld
  if Qty%=0 then print
  Qty%=1
  gosub ShowObject
NextHeld:
  next Obj%
  if Qty%=0 then print "nothing."
  return
ReadCommand:
  gosub ReadInput
  if Order$=" n " then Order$=" north "
  if Order$=" s " then Order$=" south "
  if Order$=" w " then Order$=" west "
  if Order$=" e " then Order$=" east "
  if Order$=" i " then Order$=" list "
  return
' Normalise once; whole words and
' alias precedence match the
' qualified game.
ReadInput:
  input Order$
  if Order$="" then ReadInput
  Order$=" "+Order$+" "
  for Idx%=1 to len(Order$)
  Code%=asc(mid$(Order$,Idx%,1))
  if Code%<65 then NextChar
  if Code%>90 then NextChar
  Prefix$=left$(Order$,Idx%-1)
  Prefix$=Prefix$+chr$(Code%+32)
  Order$=Prefix$+mid$(Order$,Idx%+1)
NextChar:
  next Idx%
  return
ParseCommand:
  for Item%=7 to 24
  Word$=Noun$(Item%)
  gosub FindWord
  if PosIn%>0 then FindVerb
  next Item%
  Item%=0
  Word$=" grill "
  gosub FindWord
  if PosIn%>0 then Item%=24
FindVerb:
  for Verb%=1 to 26
  Word$=Verbs$(Verb%)
  gosub FindWord
  if PosIn%>0 then MapVerb
  next Verb%
  Verb%=0
  return
MapVerb:
  if Verb%=10 then Verb%=9
  if Verb%>24 then Verb%=22
  return
FindWord:
  PosIn%=0
  Size%=len(Word$)
  Limit%=len(Order$)-Size%+1
  for PosAt%=1 to Limit%
  Part$=mid$(Order$,PosAt%,Size%)
  if Part$<>Word$ then NextPart
  PosIn%=PosAt%
  return
NextPart:
  next PosAt%
  return
' Validate free clarifications;
' complete rope/hatch actions
' return a turn cost.
CheckAction:
  if Verb%<>9 then CheckRope
  if Item%=20 then CheckRope
  print "With what weapon?"
  Result%=1
  return
CheckRope:
  if Verb%=17 then TieRope
  if Verb%=18 then UntieRope
  if Room%<>28 then CheckFloor
  if Verb%=14 then ClimbDown
CheckFloor:
  if Room%<>35 then CheckHatch
  if Verb%=13 then ClimbUp
CheckHatch:
  if Verb%<>8 then CheckLoad
  if Room%<>43 then CheckLoad
  Word$=" hatch "
  gosub FindWord
  if PosIn%>0 then OpenHatch
CheckLoad:
  if Place%(24)<>-1 then return
  if Room%=38 then GoEast
  if Room%<>39 then return
  Word$=" west "
  goto CheckPassage
GoEast:
  Word$=" east "
CheckPassage:
  gosub FindWord
  if PosIn%=0 then return
  Result%=1
  print "The grille is too large to ";
  print "fit through the shaft. You ";
  print "must leave it here."
  return
TieRope:
  Result%=1
  if Room%=28 then CheckTie
  print "There is no suitable rail ";
  print "here."
  return
CheckTie:
  if Item%=22 then FindRail
  print "Tie what?"
  return
FindRail:
  Word$=" rail "
  gosub FindWord
  if PosIn%<>0 then CheckHeld
  print "Tie it to what?"
  return
CheckHeld:
  if Place%(22)=-1 then Secure
  print "You must be carrying the rope."
  return
Secure:
  Place%(22)=28
  RopeTied%=1
  print "You tie the rope securely to ";
  print "the stone rail. It reaches ";
  print "the temple floor."
  goto UsedTurn
UntieRope:
  Result%=1
  if Room%<>28 then NoRope
  if RopeTied% then ReleaseRope
NoRope:
  print "There is no secured rope here."
  return
ReleaseRope:
  RopeTied%=0
  print "You untie the rope from the ";
  print "stone rail."
  goto UsedTurn
ClimbDown:
  Result%=1
  if RopeTied%<>0 then Descend
  print "You must tie the rope to the ";
  print "rail before climbing down."
  return
Descend:
  Room%=35
  Fatigue%=0
  print "You climb down to the temple ";
  print "floor."
  goto UsedTurn
ClimbUp:
  Result%=1
  if RopeTied%<>0 then Ascend
  print "There is no secured rope ";
  print "above you."
  return
Ascend:
  Room%=28
  Fatigue%=0
  print "You climb up to the balcony."
  goto UsedTurn
OpenHatch:
  Hatch%=43
  print "You lift the latch and open ";
  print "the service hatch."
UsedTurn:
  TurnCost%=1
  Result%=2
  return
' Dispatch has no jumps into the
' input loop; every action
' returns one result.
Act:
  if Verb%>18 then MagicWords
  if Verb%=0 then FindDirection
  if Verb%<>9 then TryAction
  Action%=3
  goto ItemAction
TryAction:
  if Verb%>=5 then OtherVerb
  Action%=Verb%
  if Action%>3 then Action%=3
  goto ItemAction
OtherVerb:
  if Foe%>0 then Defeat
  if Verb%>=7 then AskHow
  print "Nothing happens!"
  goto Clarify
AskHow:
  if Verb%>12 then UnknownVerb
  print "Please tell me how."
  goto Clarify
UnknownVerb:
  if Verb%>12 then print "I can't!"
Clarify:
  print
  Result%=1
  return
FindDirection:
  for Heading%=0 to 3
  Word$=Direction$(Heading%)
  gosub FindWord
  if PosIn%>0 then Move
  next Heading%
MagicWords:
  if Verb%=20 then Galar
  if Verb%=19 then Vard
  goto ItemAction
Move:
  if Foe%>0 then Defeat
  if Place%(8)=-1 then FindExit
  if Place%(8)=Room% then FindExit
  print "Without the compass, I lose ";
  print "my bearings!"
  Heading%=int(rnd(1)*4)
FindExit:
  ExitIndex%=Room%*4+Heading%-3
  Dest%=Exits%(ExitIndex%)
  gosub ResolveExit
  if Room%<>35 then TestHatch
  if Dest%<>37 then TestHatch
  if Gate% then TestHatch
  print "The gate is locked."
  Result%=1
  return
TestHatch:
  if Room%<>43 then TestBridge
  if Dest%<>38 then TestBridge
  if Hatch% then TestBridge
  print "The service hatch is latched ";
  print "shut."
  Result%=1
  return
TestBridge:
  if Room%<>49 then CheckExit
  if Dest%=50 then Bridge%=49
  if Dest%=48 then Bridge%=49
CheckExit:
  if Dest%<>0 then CheckFall
  print "You can't go that way."
  return
CheckFall:
  if Dest%<>128 then Arrive
  print "You stumble and fall into ";
  print "the crater and smash ";
  print "yourself to a pulp on the ";
  print "rocks below."
  Result%=3
  return
Arrive:
  if Dest%<1 then return
  Room%=Dest%
  Fatigue%=0
  return
ResolveExit:
  if Dest%=-1 then Dest%=HiddenExit%
  if Dest%=-2 then Dest%=OakDoor%
  if Dest%=-3 then Dest%=Crypt%
  if Dest%=-4 then Dest%=Hatch%
  if Dest%=-5 then Dest%=Shaft%
  if Dest%<>-6 then return
  Dest%=Bridge%
  if Bridge%=128 then Dest%=0
  return
Galar:
  if Foe%>0 then Defeat
  Fatigue%=0
  print "Suddenly a magic wind ";
  print "carries you to another ";
  print "place..."
  Room%=16
  return
Vard:
  if Room%=37 then Unseal
  print "Nothing happens here."
  return
Unseal:
  print "The eastern wall of the ";
  print "crypt slides open."
  Crypt%=38
  return
Captured:
  print "The giant bat picks you up ";
  print "and carries you to its colony."
  Room%=33
  Fatigue%=0
  Place%(5)=0
  return
Defeat:
  print "You have been killed by ";
  Obj%=Foe%
  gosub ShowObject
  Result%=3
  return
ItemAction:
  if Action%<>0 then CheckItem
  Action%=3
  Word$=" get "
  gosub FindWord
  if PosIn%=0 then TryDrop
  Action%=1
  goto CheckItem
TryDrop:
  Word$=" drop "
  gosub FindWord
  if PosIn%>0 then Action%=2
CheckItem:
  if Item%>0 then LocateItem
  if Foe%>0 then Defeat
  print "eh?"
  return
LocateItem:
  if Place%(Item%)=-1 then CheckFoe
  if Place%(Item%)=Room% then CheckFoe
  if Foe%>0 then Defeat
  print "Not here."
  return
CheckFoe:
  if Foe%=0 then ChooseAction
  if Action%<>3 then Defeat
  if Item%<>20 then Defeat
  if Place%(20)=-1 then UseItem
  goto Defeat
ChooseAction:
  if Action%=1 then TakeItem
  if Action%=2 then DropItem
  goto UseItem
TakeItem:
  Held%=0
  for Idx%=7 to 24
  if Place%(Idx%)=-1 then Held%=Held%+1
  next Idx%
  if Held%<=10 then Carry
  print "You are carrying too many ";
  print "objects."
  return
Carry:
  Place%(Item%)=-1
  if Item%=24 then Shaft%=39
  if Item%=22 then RopeTied%=0
  print "You take ";
  Obj%=Item%
  gosub ShowObject
  print
  if Item%=9 then ShowFlask
  return
DropItem:
  Place%(Item%)=Room%
  print "You drop ";
  Obj%=Item%
  gosub ShowObject
  print
  return
UseItem:
  if Item%=9 then UseFlask
  if Item%<19 then NoEffect
  if Item%>22 then NoEffect
  if Place%(Item%)=-1 then ApplyItem
  if Place%(Item%)=Room% then ApplyItem
  print "Where? I can't see it."
  return
ApplyItem:
  if Item%=19 then UseKey
  if Item%=20 then Fight
  if Item%=22 then UseRope
NoEffect:
  print "How am I supposed to use it?"
  return
UseKey:
  if Room%=2 then Unlock
  if Room%=35 then Unlock
  print "It won't open!"
  return
Unlock:
  print "You opened the door."
  if Room%<>2 then OpenGate
  Room%=1
  goto ReturnHome
OpenGate:
  Gate%=1
  Room%=37
  return
Fight:
  if Foe%<>0 then CheckSword
  print "But there's nothing to kill..."
  return
CheckSword:
  if Place%(20)=-1 then Swing
  print "You aren't carrying that."
  return
Swing:
  Fatigue%=Fatigue%+1
  if rnd(1)*7+15>Fatigue% then Strike
  print "You swing with your sword ";
  print "but miss and the creature ";
  print "smashes your skull."
  Result%=3
  return
Strike:
  if rnd(1)<.38 then Victory
  Obj%=int(rnd(1)*4)
  if Foe%=5 then Captured
  if Obj%<>0 then Deflect
  print "You attack but the creature ";
  print "moves aside."
  return
Deflect:
  if Obj%<>1 then Stun
  print "The creature deflects your ";
  print "blow."
  return
Stun:
  if Obj%<>2 then MissBlow
  print "The foe is stunned but ";
  print "quickly regains its balance."
  return
MissBlow:
  if Foe%<>4 then Miss
  print "You miss and the dragon ";
  print "breathes fire at you."
  return
Miss:
  print "You miss and the creature ";
  print "strikes back."
  return
Victory:
  print "The sword strikes home and ";
  print "your foe dies."
  Place%(Foe%)=0
  if Foe%=4 then ClearFoe
  print "Suddenly a black cloud ";
  print "descends and the corpse ";
  print "vaporises into nothing."
ClearFoe:
  Foe%=0
  Fatigue%=0
  return
UseFlask:
  Word$=Noun$(21)
  gosub FindWord
  if PosIn%=0 then ShowFlask
  if Place%(21)=-1 then CheckSealRoom
  print "You need to carry the crystal."
  return
CheckSealRoom:
  if Room%=20 then BreakSeal
  print "The seal glints briefly. ";
  print "Nothing else happens."
  return
BreakSeal:
  print "A thread of blue light leaps ";
  print "from the crystal. The flask ";
  print "cracks."
  print "Pale fire races along the ";
  print "iron bands. The oak groans ";
  print "and bursts inwards."
  print "Beyond the smoke a passage ";
  print "leads east."
  OakDoor%=19
  Place%(9)=0
  return
ShowFlask:
  print "The flask holds enchanted ";
  print "powder."
  print "Its seal reads: 'Use with ";
  print "the crystal. Stand well back.'"
  return
UseRope:
  Result%=1
  if Room%<>28 then NoRail
  print "The stone rail looks strong ";
  print "enough to hold the rope."
  return
NoRail:
  print "There is nowhere to fasten ";
  print "the rope here."
  return
ScoreGame:
  Points%=0
  for Idx%=7 to 17
  Qty%=Initial%(Idx%+24)
  if Place%(Idx%)=1 then DoubleIt
  if Place%(Idx%)<>-1 then NextPrize
  if Room%=1 then DoubleIt
  Points%=Points%+Qty%
  goto NextPrize
DoubleIt:
  Points%=Points%+Qty%*2
NextPrize:
  next Idx%
  return
RankPlayer:
  print "This gives you an ";
  print "adventurer's ranking of:"
  if Points%>=20 then Loser
  print "Hopeless beginner"
  return
Loser:
  if Points%>=50 then Viking
  print "Experienced loser"
  return
Viking:
  if Points%>=100 then Excellent
  print "Average Viking"
  return
Excellent:
  if Points%>=126 then Perfect
  print "Excellent... but you've left ";
  print "something behind!"
  return
Perfect:
  if Points%<>126 then RankDone
  print "Perfectionist and genius!!"
RankDone:
  return
ReturnHome:
  print "Welcome home!"
  for Idx%=7 to 17
  if Idx%=8 then NextLoot
  if Idx%=9 then NextLoot
  if Place%(Idx%)<>-1 then NextLoot
  Place%(Idx%)=1
NextLoot:
  next Idx%
  gosub ScoreGame
  print "Your score is";Points%;
  print " out of 126."
  gosub RankPlayer
  if Points%<>126 then FinishHome
  print "For a moment the little bark ";
  print "hut feels like a king's hall."
  print "The lost treasures of ";
  print "Svartalfheim gleam before ";
  print "you. Your quest is complete!"
FinishHome:
  print "QUIT to finish, or leave to ";
  print "seek more treasure."
  return
  end
  data 2,0,0,0,0,0,3,4,0,0,5,2,0,0,2
  data 9,0,6,0,3,5,0,7,8,0,0,128
  data 6,0,0,6,0,0,10,4,0,9,11,0,0,10
  data 12,0,0,11,0,13,15,0,14,0,12,13
  data 16
  data 0,0,0,0,12,0,14,18,0,17,0,0,16
  data 0,16,0,23,0,0,0,20,0,0,21,0,-2
  data 20
  data 24,0,22,0,23,21,0,22,0,0,18,21
  data 26,0,0,0,0,26,0,24,27,29,25,26
  data 0,0,28
  data 0,0,27,0,0,33,30,26,0,0,32,29
  data 32,0,0,34,0,31,0,30,29,0,34,0
  data 0,0,31
  data 33,37,0,0,0,39,0,0,40,0,35,0
  data -3,-4,0,37,-5,0,36,38,0,45,48
  data 36,0,0,0
  data 54,42,0,0,41,43,46,38,42,44,0
  data 0,43,0,47,40,0,0,0,43,47,0,0
  data 45,0,46,40
  data 0,0,-6,0,0,48,50,0,52,49,51,0
  data 0,50,0,50,0,53,0,54,0,0,52,0
  data 53,0,41
  data "n evil"," wizard "," fiery"
  data " demon ","n axe-wielding"
  data " troll "," fire-breathing"
  data " dragon "," giant"," bat "
  data "n old and gnarled"," dwarf "
  data " gold"," coin "
  data " useful-looking"," compass "
  data " sealed"," flask "
  data " blood-red"," ruby "
  data " sparkling"," diamond "
  data " moon-like"," pearl "
  data "n interesting"," stone "
  data " diamond-studded"," ring "
  data " magic"," pendant "
  data " most holy"," grail "
  data " mirror-like"," shield "
  data " nondescript black"," box "
  data "n old and rusty"," key "
  data " double-bladed"," sword "
  data " small glowing"," crystal "
  data " thin and tatty"," rope "
  data " red house"," brick "
  data " rusty ventilation"
  data " grille "
  data 36,19,10,14,17,47,8,1,51,45,22
  data 46,54,19,19,19,19,0,34,7,16,15
  data 24,38
  data 0,0,0,0,0,0,1,2,3,4,5,6,7,8,9
  data 10,11,0,0,0,0,0,0,0
  data " north "," south "," west "
  data " east "
  data " take "," put "," using "
  data " with "," cut "," break "
  data " unlock "," open "," kill "
  data " attack "
  data " light "," burn "," up "
  data " down "," jump "," swim "
  data " tie "," untie "," vard "
  data " galar "
  data " look "," list "," score "
  data " quit "," inventory "
  data " invent "
