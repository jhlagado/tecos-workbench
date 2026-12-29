' Bounce: BASIC sprites on the VDP
' Tap A, D, W or S to steer the ship.
' Arrow keys work too. Q quits.
' ROM video claims the screen; glyph
' unpacks a character's 8x8 rows.
def call Video=rom 3
def call Glyph=rom 17
' VDP services: register, fill, write.
def call VdpReg="VDP",3,8
def call VdpFill="VDP",3,9
def call VdpWrite="VDP",3,10
NAME_BASE=6144:COLOR_BASE=8192
SPRITE_BASE=6912:PAT_BASE=14336
VDP_CTRL%=191
call Video,b=1
' Graphics I, 16x16 sprites. Names at
' &H1800, colours &H2000, sprites
' &H1B00, patterns &H3800.
for Idx%=0 to 7
  read Byte%
  call VdpReg,b=Idx%,a=Byte%
next
data 0,194,6,128,0,54,7,1
call VdpFill,hl=0,de=16384,a=0
' Load ROM glyphs 32 to 127.
Gly$="12345678"
for Code%=32 to 127
  call Glyph,b=Code%,hl=Gly$
  call VdpWrite,hl=8*Code%,de=Gly$,bc=8
next
' Stars 1 and 2, brick 8.
Pat$=""
for Idx%=1 to 16
  read Byte%:Pat$=Pat$+chr$(Byte%)
next
call VdpWrite,hl=8,de=Pat$,bc=16
data 0,0,0,16,0,0,0,0
data 16,16,124,56,108,68,0,0
Pat$=""
for Idx%=1 to 8
  read Byte%:Pat$=Pat$+chr$(Byte%)
next
call VdpWrite,hl=64,de=Pat$,bc=8
data 255,128,128,128
data 255,8,8,8
' Yellow text, white stars, red bricks.
call VdpFill,hl=COLOR_BASE,de=32,a=177
call VdpFill,hl=COLOR_BASE,de=1,a=241
call VdpFill,hl=COLOR_BASE+1,de=1,a=134
' Brick wall and random stars.
call VdpFill,hl=NAME_BASE,de=768,a=32
call VdpFill,hl=NAME_BASE,de=32,a=8
call VdpFill,hl=NAME_BASE+736,de=32,a=8
for Idx%=1 to 22
  RowAddr=NAME_BASE+32*Idx%
  call VdpFill,hl=RowAddr,de=1,a=8
  call VdpFill,hl=RowAddr+31,de=1,a=8
next
for Idx%=1 to 40
  Row=2+int(rnd(1)*20)
  Col=1+int(rnd(1)*30)
  Star=1+int(rnd(1)*2)
  Addr=NAME_BASE+32*Row+Col
  call VdpFill,hl=Addr,de=1,a=Star
next
Title$=" BASIC ON THE VDP "
Size%=len(Title$):Addr=NAME_BASE+2
call VdpWrite,hl=Addr,de=Title$,bc=Size%
' Sprites: a ball and a ship.
Spr$=""
for Idx%=1 to 64
  read Byte%:Spr$=Spr$+chr$(Byte%)
next
call VdpWrite,hl=PAT_BASE,de=Spr$,bc=64
data 7,31,63,127,127,255,255,255
data 255,255,255,127,127,63,31,7
data 224,248,252,254,254,255,255,255
data 255,255,255,254,254,252,248,224
data 1,3,3,7,7,15,31,63
data 127,255,255,249,240,224,192,128
data 128,192,192,224,224,240,248,252
data 254,255,255,159,15,7,3,1
' Balls 0 to 3 and ship 4.
' BASC uses 16-bit code for integers.
dim BallX%(3),BallY%(3)
dim BallDx%(3),BallDy%(3),BallAddr%(3)
for Idx%=0 to 3
  BallX%(Idx%)=20+Idx%*48
  BallY%(Idx%)=20+Idx%*30
  BallDx%(Idx%)=1+Idx%
  BallDy%(Idx%)=4-Idx%
  read Col%
  Addr=SPRITE_BASE+4*Idx%
  BallAddr%(Idx%)=Addr
  call VdpFill,hl=Addr+2,de=1,a=0
  call VdpFill,hl=Addr+3,de=1,a=Col%
next
data 8,3,7,13
ShipX%=120:ShipY%=150
call VdpFill,hl=6930,de=1,a=4
call VdpFill,hl=6931,de=1,a=15
call VdpFill,hl=6932,de=1,a=208
Score%=0:gosub DrawScore
call VdpFill,hl=6928,de=1,a=ShipY%
call VdpFill,hl=6929,de=1,a=ShipX%
' Main loop: one frame per pass.
do
  gosub WaitFrame
  for I%=0 to 3
    Bx%=BallX%(I%)+BallDx%(I%)
    if Bx%<8 or Bx%>232 then
      BallDx%(I%)=0-BallDx%(I%)
      Bx%=Bx%+BallDx%(I%)*2
    end if
    BallX%(I%)=Bx%
    By%=BallY%(I%)+BallDy%(I%)
    if By%<8 or By%>168 then
      BallDy%(I%)=0-BallDy%(I%)
      By%=By%+BallDy%(I%)*2
    end if
    BallY%(I%)=By%
    ' Catch a falling ball.
    if BallDy%(I%)>0 then
      Dx%=Bx%-ShipX%
      if Dx%<0 then Dx%=0-Dx%
      Dy%=By%-ShipY%
      if Dy%<0 then Dy%=0-Dy%
      if Dx%<14 and Dy%<14 then
        BallDy%(I%)=0-BallDy%(I%)
        Score%=Score%+1
        gosub DrawScore
      end if
    end if
    Addr%=BallAddr%(I%)
    call VdpFill,hl=Addr%,de=1,a=By%
    Addr%=Addr%+1
    call VdpFill,hl=Addr%,de=1,a=Bx%
  next
  Ch$=inkey$
  if Ch$="" then continue do
  if Ch$=chr$(27) then gosub ReadArrow
  if Ch$="Q" or Ch$="q" then
    exit do
  elseif Ch$="A" or Ch$="a" then
    if ShipX%>12 then ShipX%=ShipX%-6
  elseif Ch$="D" or Ch$="d" then
    if ShipX%<228 then ShipX%=ShipX%+6
  elseif Ch$="W" or Ch$="w" then
    if ShipY%>12 then ShipY%=ShipY%-6
  elseif Ch$="S" or Ch$="s" then
    if ShipY%<164 then ShipY%=ShipY%+6
  end if
  call VdpFill,hl=6928,de=1,a=ShipY%
  call VdpFill,hl=6929,de=1,a=ShipX%
loop
call Video,b=0
print "THANKS FOR PLAYING. SCORE";Score%
end
DrawScore:
' Show the score on the bottom wall.
Text$=" SCORE"+str$(Score%)+" "
Size%=len(Text$)
call VdpWrite,hl=6882,de=Text$,bc=Size%
return
WaitFrame:
' Wait briefly for the next frame.
Tick%=0
do
  Tick%=Tick%+1
  if Tick%>=300 then exit do
  if inp(VDP_CTRL%)>=128 then exit do
loop
return
ReadArrow:
' Arrows send ESC, "[" and A/B/C/D.
' Map these to W, S, D and A.
Ch$="":gosub WaitByte
if Esc$<>"[" then return
gosub WaitByte
if Esc$="A" then
  Ch$="W"
elseif Esc$="B" then
  Ch$="S"
elseif Esc$="C" then
  Ch$="D"
elseif Esc$="D" then
  Ch$="A"
end if
return
WaitByte:
' Wait briefly for the next byte.
Tick%=0
do
  Esc$=inkey$
  if Esc$<>"" then exit do
  Tick%=Tick%+1
  if Tick%>=50 then exit do
loop
return
