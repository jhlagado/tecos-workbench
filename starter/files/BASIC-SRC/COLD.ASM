; Cold start, over the work areas.

Part      EQU   3
%include "BIND.INC"
%include "LAYOUT.INC"
%include "DEFAULT.INC"
%include "VARS.INC"

  ORG EditWork
edMain:
  ld sp,EdStkTop
  ld hl,(Base)
  ld (Clip),hl

; One empty row, then the zero word at
; the top of memory that ends a program.
  ld hl,(6)
  xor a
  dec hl
  ld (hl),a
  dec hl
  ld (hl),a
  ld (TextEnd),hl
  dec a
  dec hl
  ld (hl),a
  dec hl
  ld (hl),a
  dec hl
  ld (hl),3
  ld (Win),hl
  ld (Cursor),hl
  call pkInit
  call edReset
  ld hl,Record
  ld de,BcArgs
  ld bc,128
  ldir
  ld a,(FileFCB+9)
  cp 32
  jr nz,bootLoad
  ld hl,BasType
  ld de,FileFCB+9
  ld c,3
  ldir
bootLoad:
; Both LDIRs finish with BC zero. Keep
; the tail for a possible compiler reply.
  ld hl,BcArgs
  ld c,(hl)
  inc hl
  ld a,c
  or a
  jr z,bootOpen
  ld a,'/'
  cpir
  call z,edBootC
bootOpen:
  ld a,($5D)
  cp 32
  jp z,edShow
  push hl
  push bc
  call edFirst
  pop bc
  pop hl

; After /, cursor, CRC, physical row
; and the diagnostic. Words use A..P.
  ld a,c
  cp 14
  jp c,edShow
  push hl
  add hl,bc
  ld (hl),'$'
  pop de
  call bcRead
  ld bc,(Win)
  add hl,bc
  jp c,edShow
  push hl
  ex de,hl
  push hl
  call bcHash
  pop de
  push hl
  call bcRead
  pop bc
  or a
  sbc hl,bc
  jr nz,bcStale
  call bcRead
  ex de,hl
  pop bc
  push hl        ; message
  ld a,(hl)      ; result category
  sub '0'
  cp 8
  jp nc,edShow
  inc hl
  ex (sp),hl     ; diagnostic text
  ld a,d
  or e
  jr nz,bcRow
  ld h,b
  ld l,c
  call pValid
  jr bcAt
bcRow:
  call pSeek
bcAt:
  ld (Cursor),hl
  call pArrive
  pop de
  jp edError
bcStale:
  ld de,StaleMsg
  jp edError
StaleMsg: DB    "Source changed$"

bcRead:
  ld hl,0
  ld b,4
bcDigit:
  ld a,(de)
  inc de
  sub 'A'
  cp 16
  jp nc,edShow
  add hl,hl
  add hl,hl
  add hl,hl
  add hl,hl
  or l
  ld l,a
  djnz bcDigit
  ret

; Go to a physical row or reject an
; invalid compiler reply.
pSeek:
  ld hl,(Win)
pSeekN:
  dec de
  ld a,d
  or e
  ret z
  push de
  call pNextRow
  jr z,bcStale
  pop de
  jr pSeekN

; A returned packed offset must point
; to an actual header, even if the file
; hash matches and the tail is damaged.
pValid:
  ex de,hl
  ld hl,(Win)
pCheckAt:
  or a
  sbc hl,de
  add hl,de
  ret z
  push de
  call pNextRow
  jr z,bcStale
  pop de
  jr pCheckAt

FileEnd:

%IF PassNo
Exports:
  DB "BootLen EQU ",0
  DW FileEnd-EditWork
  DW $-Exports
  DB $FF
%ELSE
  DB "END"       ; length check
%ENDIF
