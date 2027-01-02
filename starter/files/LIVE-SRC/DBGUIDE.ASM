; First records follow the view order,
; then one context per view. Code
; lends its slot to End and Names
; lends its slot to Find.
; Each holds two links, a format tag
; and four rows. FF ends the chain.

lcdHelp:
  call whyA
  ld a,NVIEW     ; Program ended
  jr nz,.open
  ld a,(LcdView)

.open:
  call guide
  jp nc,lcdStop
%IF Tbug
noHelp:
%ENDIF
  call say
%IF Tbug
  ISTR "No help"
%ELSE
  ISTR "No help file"
%ENDIF
  jp lcdStop

; Keep the field and selection intact.
; Find displays its prompt over row 4.

fldHelp:
  ld hl,(WordType)
  ld a,h         ; MmEdit
  or l
  jr nz,.edit
  ld a,NVIEW+V_SYMS
  call guide
  ld a,20
  ld (MsgN),a
%IF Tbug
  call vWidth
  jp nz,lcdShow
  ld hl,LcdMem
  ld bc,3
  jp vFind
%ELSE
  jp lcdShow
%ENDIF

.edit:
  ld a,(LcdView)
  add a,NVIEW    ; entry by view
  call guide
  jp lcdShow

%IF Tbug
HlpName:  DB    1,"TBUG    "
%ELSE
HlpName:  DB    1,"LIVE    "
%ENDIF

; A gives the first record. Carry on
; missing or incompatible help.

%IF Tbug
; Open the file and keep A in D.
hlpOpen:
%ELSE
guide:
%ENDIF
  push af
  call userIn
  ld a,'H'
  ld hl,'P'*256+'L'
  ld de,HlpName
  call nameOf
  ld a,(StopTag+1) ; LIVE's FCB drive
  ld (WorkFcb),a
  call fOpen
  pop de         ; D first record
  jp c,fileEnd
%IF Tbug
  ret

guide:
  call hlpOpen
  ret c
%ENDIF
  push de

; Borrow the reference record. Find
; keeps its miss masks in SvcArena.

  xor a
  ld (rowCount),a
  ld de,NBuf
  call dmaAt
  pop de
  ld a,d

.read:
  ld (WorkFcb+33),a
  ld c,33
  call fCall
  or a
  jr nz,.bad
  ld hl,NBuf+2
  ld a,(hl)
  cp $A5
  jr nz,.bad
  inc hl
%IF Tbug
  call vGuide
%ELSE
  call lcdDraw
%ENDIF

.key:
  call keyNext
  cp K_ESC
  jr z,.done
  cp K_1
  jr nz,.turn
  ld a,c
  cp KM_FN
  jr z,.done
  jr .key

.turn:
  sub K_LEFT
  cp 2
  jr nc,.key
  ld hl,NBuf
  call addA
  ld a,(hl)
  cp $FF
  jr z,.key
  jr .read

.bad:
  scf

.done:
%IF Tbug
hlpEnd:
%ENDIF
  push af
  call savClose
  pop af
  jp fileEnd
