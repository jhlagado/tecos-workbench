' Conway's Game of Life on the VDP
' R new field, Q quit
def call Video=rom 3
def call Glyph=rom 17
def call VdpReg="VDP",3,8
def call VdpFill="VDP",3,9
def call VdpWrite="VDP",3,10
GRID_W%=32:GRID_H%=24
VDP_DATA%=190:VDP_CTRL%=191
Stride%=GRID_W%+2:TwoRow%=Stride%*2
PrevCol%=Stride%-1:NextCol%=Stride%+1
DownDiag%=TwoRow%+1
TileW%=GRID_W%/2:TileH%=GRID_H%/2
BufLen%=Stride%*(GRID_H%+2)
dim Grid%(BufLen%*2)
dim RowLo%(TileH%),RowHi%(TileH%*2)
call Video,b=1
for Idx%=0 to 7
  read Byte%
  call VdpReg,b=Idx%,a=Byte%
next
data 0,192,6,128,0,54,7,1
call VdpFill,hl=0,de=16384,a=0
call VdpFill,hl=6912,de=1,a=208
' Load uppercase ROM glyphs.
Gly$="12345678"
for Code%=32 to 90
  call Glyph,b=Code%,hl=Gly$
  call VdpWrite,hl=8*Code%,de=Gly$,bc=8
next
' Build 16 four-cell tile patterns.
Pat$=""
for Code%=0 to 15
  Top%=(Code% and 1)*224+(Code% and 2)*7
  Bot%=(Code% and 4)*56
  Bot%=Bot%+(Code% and 8)*7/4
  Pat$=Pat$+chr$(Top%)+chr$(Top%)
  Pat$=Pat$+chr$(Top%)+chr$(0)
  Pat$=Pat$+chr$(Bot%)+chr$(Bot%)
  Pat$=Pat$+chr$(Bot%)+chr$(0)
next
call VdpWrite,hl=0,de=Pat$,bc=128
call VdpFill,hl=128,de=8,a=255
call VdpFill,hl=8192,de=32,a=241
call VdpFill,hl=8192,de=2,a=177
call VdpFill,hl=8194,de=1,a=68
' Frame both name-table pages.
OrgX%=int((32-TileW%)/2)
OrgY%=int((24-TileH%)/2)
for Page=6144 to 7168 step 1024
  call VdpFill,hl=Page,de=768,a=32
  for Row%=OrgY%-1 to OrgY%+TileH%
    Addr=Page+32*Row%+OrgX%-1
    Span%=TileW%+2
    call VdpFill,hl=Addr,de=Span%,a=16
  next Row%
  Msg$="CONWAY'S LIFE"
  Size%=len(Msg$)
  Addr=Page+64+16-int(Size%/2)
  call VdpWrite,hl=Addr,de=Msg$,bc=Size%
  Help$="R NEW FIELD   Q QUIT"
  Cnt%=len(Help$)
  Addr=Page+672+16-int(Cnt%/2)
  call VdpWrite,hl=Addr,de=Help$,bc=Cnt%
next Page
for Row%=1 to TileH%
  Addr=6144+32*(OrgY%+Row%-1)+OrgX%
  RowLo%(Row%)=Addr and 255
  RowHi%(Row%)=int(Addr/256)+64
  RowHi%(Row%+TileH%)=RowHi%(Row%)+4
next
GenBase%=6144+32*(OrgY%+TileH%+1)+OrgX%
' Outer loop: seed a new field on R.
do
  call VdpReg,b=2,a=6
  Gen%=0:CurOff%=0
  for Row%=1 to TileH%
    out VDP_CTRL%,RowLo%(Row%)
    out VDP_CTRL%,RowHi%(Row%)
    Base%=(Row%+Row%-1)*Stride%
    EndC%=Base%+GRID_W%
    for C%=Base%+2 to EndC% step 2
      Bits%=rnd(1)*256:Code%=Bits%\16
      Code%=Code% and Bits%
      Grid%(C%-1)=Code% and 1
      Half%=Code%\2
      Grid%(C%)=Half% and 1
      Half%=Half%\2
      Grid%(C%+PrevCol%)=Half% and 1
      Grid%(C%+Stride%)=Code%\8
      out VDP_DATA%,Code%
    next C%
  next Row%
  ' Inner loop: step one generation.
  Quit%=0
  do
    NextOff%=BufLen%-CurOff%
    Delta%=NextOff%-CurOff%
    DstTL%=Delta%-1
    DstBL%=PrevCol%+Delta%
    DstBR%=Stride%+Delta%
    Base%=CurOff%-Stride%
    if NextOff%<>0 then
      PageHi%=TileH%
      GenAddr%=GenBase%+1024
      FrameReg%=7
    else
      PageHi%=0
      GenAddr%=GenBase%
      FrameReg%=6
    end if
    for Row%=1 to TileH%
      out VDP_CTRL%,RowLo%(Row%)
      out VDP_CTRL%,RowHi%(Row%+PageHi%)
      Base%=Base%+TwoRow%
      Duo%=Grid%(Base%+1)
      Duo%=Duo%+Grid%(Base%+NextCol%)
      MidA%=Duo%+Grid%(Base%-PrevCol%)
      MidB%=Duo%+Grid%(Base%+DownDiag%)
      LeftA%=0:LeftB%=0
      EndC%=Base%+GRID_W%
      for C%=Base%+2 to EndC% step 2
        Duo%=Grid%(C%)+Grid%(C%+Stride%)
        CurA%=Duo%+Grid%(C%-Stride%)
        CurB%=Duo%+Grid%(C%+TwoRow%)
        Duo%=Grid%(C%+1)
        Duo%=Duo%+Grid%(C%+NextCol%)
        RightA%=Duo%+Grid%(C%-PrevCol%)
        RightB%=Duo%+Grid%(C%+DownDiag%)
        Sum%=MidB%+CurB%+RightB%
        if Sum%=3 then
          Live%=1
        elseif Sum%=4 then
          Live%=Grid%(C%+Stride%)
        else
          Live%=0
        end if
        Grid%(C%+DstBR%)=Live%
        Code%=Live%
        Sum%=LeftB%+MidB%+CurB%
        if Sum%=3 then
          Live%=1
        elseif Sum%=4 then
          Live%=Grid%(C%+PrevCol%)
        else
          Live%=0
        end if
        Grid%(C%+DstBL%)=Live%
        Code%=Code%+Code%+Live%
        Sum%=MidA%+CurA%+RightA%
        if Sum%=3 then
          Live%=1
        elseif Sum%=4 then
          Live%=Grid%(C%)
        else
          Live%=0
        end if
        Grid%(C%+Delta%)=Live%
        Code%=Code%+Code%+Live%
        Sum%=LeftA%+MidA%+CurA%
        if Sum%=3 then
          Live%=1
        elseif Sum%=4 then
          Live%=Grid%(C%-1)
        else
          Live%=0
        end if
        Grid%(C%+DstTL%)=Live%
        Code%=Code%+Code%+Live%
        out VDP_DATA%,Code%
        LeftA%=CurA%:MidA%=RightA%
        LeftB%=CurB%:MidB%=RightB%
      next C%
    next Row%
    CurOff%=NextOff%:Gen%=Gen%+1
    T$="GENERATION"+str$(Gen%)
    Size%=len(T$):Addr=GenAddr%
    call VdpWrite,hl=Addr,de=T$,bc=Size%
    call VdpReg,b=2,a=FrameReg%
    Ch$=inkey$
    if Ch$="Q" or Ch$="q" then
      Quit%=1:exit do
    elseif Ch$="R" or Ch$="r" then
      exit do
    end if
  loop
  if Quit% then exit do
loop
call Video,b=0
print Gen%;"GENERATIONS"
end
