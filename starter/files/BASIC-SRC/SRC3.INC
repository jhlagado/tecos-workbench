  inc hl
  ld h,(hl)
  ld l,a
  ld a,c
  or a
  ret z
  ldir
  ret
ST_CMP:
  ld (SRLEFT),hl
  ld (SRMASK),a
  ld b,(hl)
  inc hl
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ex de,hl
  ld c,(hl)
  inc hl
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ex de,hl
STCLOOP:
  ld a,b
  or a
  jr z,STCLEND
  ld a,c
  or a
  jr z,STCGT
  ld a,(de)
  cp (hl)
  jr c,STCGT
  jr nz,STCLT
  inc hl
  inc de
  dec b
  dec c
  jr STCLOOP
STCLEND:
  ld a,c
  or a
  ld a,2
  jr z,STCSET
STCLT:
  ld a,4
  jr STCSET
STCGT:
  ld a,1
STCSET:
  ld hl,SRMASK
  and (hl)
  add a,$FF      ; carry on true
  sbc a,a
  ld hl,(SRLEFT)
  dec hl
  ld (hl),2
  inc hl
  ld (hl),a
  inc hl
  ld (hl),a
  ret
STALLOC:
  ld (SRWANT),a
  ld hl,0
  or a
  ret z
  call STTRY
  ret nc
  call ST_GC
  ld a,(SRWANT)
  call STTRY
  ret nc
  jp outMem
STTRY:
  ld e,a
  ld d,0
  ld hl,(RT_CTX+12)
  or a
  sbc hl,de
  ret c
  ex de,hl
  ld hl,(RT_CTX+10)
  or a
  sbc hl,de
  jr z,STTFIT
  ccf
  ret c
STTFIT:
  ex de,hl
  ld (RT_CTX+12),hl
  ret
STLONG:
  ld de,STLNG
  ld b,STLNGN
  jp rtError
ST_GC:
  ld hl,(Clip)
  ld (SRTOP),hl
STGLOOP:
  ld hl,0
  ld (SRBEST),hl
  ld hl,STFIND
  ld (SRVISIT),hl
  call STWALK
  ld hl,(SRBEST)
  ld a,h
  or l
  jr z,STGDONE
  ld a,(SRBLEN)
  ld c,a
  ld b,0
  ld hl,(SRTOP)
  or a
  sbc hl,bc
  ld (SRTOP),hl
  ex de,hl
  ld hl,(SRBEST)
  or a
  sbc hl,de
  jr z,STGFIX
  add hl,de
  add hl,bc
  dec hl
  ex de,hl
  add hl,bc
  dec hl
  ex de,hl
  lddr
STGFIX:
  ld hl,STREPT
  ld (SRVISIT),hl
  call STWALK
  jr STGLOOP
STGDONE:
  ld hl,(SRTOP)
  ld (RT_CTX+12),hl
  ret
STWALK:
  ld hl,(StrBase)
  ld de,(StrLen)
STWCELL:
  ld a,d
  or e
  jr z,STWSLOT
  call STVISIT
  inc hl
  inc hl
  inc hl
  dec de
  dec de
  dec de
  jr STWCELL
STWSLOT:
  ld hl,VStk
STWSLP:
  ex de,hl
  ld hl,(RT_CTX+8)
  or a
  sbc hl,de
  ex de,hl
  jr z,STWARR
  jr c,STWARR
  ld a,(hl)
  inc hl
  dec a
  call z,STVISIT
  ld de,4
  add hl,de
  jr STWSLP
STWARR:
  ld hl,(RT_CTX+20)
  ld a,h
  or l
  ret z
STWBLK:
  ex de,hl
  ld hl,(RT_CTX+10)
  or a
  sbc hl,de
  ex de,hl
  ret z
  ld b,(hl)
  inc hl
  ld c,(hl)
  inc hl
  ld de,1
STWDIM:
  push bc
  ld a,(hl)
  inc hl
  push hl
  ld h,(hl)
  ld l,a
  call ARMUL
  ex de,hl
  pop hl
  inc hl
  pop bc
  djnz STWDIM
  ld a,c
  cp 3
  jr nz,STWSKIP
STWELEM:
  ld a,d
  or e
  jr z,STWBLK
  call STVISIT
  inc hl
  inc hl
  inc hl
  dec de
  jr STWELEM
STWSKIP:
  push hl
  ex de,hl
  ld e,c
  ld d,0
  call ARMUL
  pop de
  add hl,de
  jr STWBLK
STVISIT:
  push hl
  push de
  push bc
  call STCALL
  pop bc
  pop de
  pop hl
  ret
STCALL:
  push hl
  ld hl,(SRVISIT)
  ex (sp),hl
  ret
STFIND:
  ld a,(hl)
  or a
  ret z
  ld c,a
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld hl,(RT_CTX+12)
  ex de,hl
  or a
  sbc hl,de
  ret c
  add hl,de
  ex de,hl
  ld hl,(SRTOP)
  scf
  sbc hl,de
  ret c
  ld hl,(SRBEST)
  scf
  sbc hl,de
  ret nc
  ld (SRBEST),de
  ld a,c
  ld (SRBLEN),a
  ret
STREPT:
  inc hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  push hl
  ld hl,(SRBEST)
  or a
  sbc hl,de
  pop hl
  ret nz
  ld de,(SRTOP)
  ld (hl),d
  dec hl
  ld (hl),e
  ret
          DB    15
STLNG:    DB    "?STRING TOO LONG"
STLNGN    EQU   $-STLNG
SRLEFT    EQU   FWORK+0
SRRIGHT   EQU   FWORK+2
SRTOP     EQU   FWORK+6
SRBEST    EQU   FWORK+8
SRVISIT   EQU   FWORK+10
SRMASK    EQU   FWORK+12
SRWANT    EQU   FWORK+13
SRBLEN    EQU   FWORK+14
SROFF     EQU   FWORK+15
AR_SUB:
  ld d,h
  ld e,l
  push hl
  call F32I16
  pop hl
  inc hl
  bit 7,(hl)
  jp nz,ARIQ
  ret
AR_DIM:
  call ARSAVE
  ld a,(hl)
  inc hl
  or (hl)
  jp nz,ARREDIM
  xor a
  jp ARALLOC
AR_ONE:
  ld b,h
  ld c,l
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  or h
  jr z,ARONEGEN
  ld a,(hl)
  dec a
  jr nz,ARONEGEN
  inc hl
  inc hl
  ld a,e
  sub (hl)
  inc hl
  ld a,d
  sbc a,(hl)
  jr nc,ARONEGEN
  inc hl
  ex de,hl
  add hl,hl
  add hl,de
  ret
ARONEGEN:
  ld h,b
  ld l,c
  bit 7,d
  jp nz,ARIQ
  ld (ARWORD),de
  ld de,ARWORD
  ld bc,$0102
AR_ADR:
  call ARSAVE
  dec b
  jr nz,ARAGEN
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  or h
  jr z,ARAGEN
  ld a,(hl)
  dec a
  jr nz,ARAGEN
  ld b,h
  ld c,l
  inc hl
  inc hl
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ex de,hl
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ex de,hl
  scf
  sbc hl,de
  jr c,ARAGEN
  ld h,d
  ld l,e
  add hl,hl
  ld a,(ARSIZE)
  cp 3
  jr c,ARAONE
  add hl,de
  jr z,ARAONE
  add hl,de
ARAONE:
  add hl,bc
  ld bc,4
  add hl,bc
  ret
ARAGEN:
  ld hl,(ARCELL)
  ld a,(hl)
  inc hl
  or (hl)
  ld a,1
  call z,ARALLOC
  ld hl,(ARCELL)
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld (ARBLOCK),de
  ld a,(de)
  ld hl,ARN
  cp (hl)
  jp nz,ARBAD
  ld hl,0
  ld (ARACC),hl
  ld b,a
  ld c,b
ARAFOLD:
  dec c
  push bc
  call ARSLOTK
  push de
  call ARSIZEK
  pop de
  push hl
  or a
  sbc hl,de
  pop hl
  jp c,ARBAD
  jp z,ARBAD
  push de
  ex de,hl
  ld hl,(ARACC)
  ld a,h
  or l
  call nz,ARMUL
  pop de
  add hl,de
  ld (ARACC),hl
  pop bc
  djnz ARAFOLD
  ld hl,(ARACC)
  ld d,h
  ld e,l
  add hl,hl
  ld a,(ARSIZE)
  cp 3
  jr c,ARAOFF
  add hl,de
  jr z,ARAOFF
  add hl,de
ARAOFF:
  ex de,hl
  ld a,(ARN)
  ld l,a
  ld h,0
  inc hl
  add hl,hl
  add hl,de
  ld de,(ARBLOCK)
  add hl,de
  ret
ARSAVE:
  ld (ARCELL),hl
  ld (ARSLOT),de
  ld a,b
  ld (ARN),a
  ld a,c
  ld (ARSIZE),a
  ret
ARSLOTK:
  ld l,c
  ld h,0
  ld e,l
  ld d,h
  add hl,hl
  add hl,hl
  add hl,de
  ld de,(ARSLOT)
  add hl,de
  ld e,(hl)
  inc hl
  ld d,(hl)
  ret
ARSIZEK:
  ld l,c
  ld h,0
  add hl,hl
  inc hl
  inc hl
  ld de,(ARBLOCK)
  add hl,de
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ret
ARALLOC:
  ld (ARAUTO),a
  ld hl,1
  ld (ARACC),hl
  ld a,(ARN)
  ld c,a
ARCOUNT:
  dec c
  call ARSIZEC
  push bc
  ld hl,(ARACC)
  call ARMUL
  pop bc
  jp c,outMem
  ld (ARACC),hl
  inc c
  dec c
  jr nz,ARCOUNT
  ld a,(ARSIZE)
  ld e,a
  ld d,0
  call ARMUL
  jp c,outMem
  ld a,(ARN)
  ld e,a
  ld d,0
  inc de
  ex de,hl
  add hl,hl
  add hl,de
  jp c,outMem
  ld (ARBYTES),hl
  xor a
  ld (ARTRIED),a
ARROOM:
  ld hl,(RT_CTX+10)
  ld de,(ARBYTES)
  add hl,de
  jr c,ARGC
  ex de,hl
  ld hl,(RT_CTX+12)
  or a
  sbc hl,de
  jr nc,ARFITS
ARGC:
  ld a,(ARTRIED)
  or a
  jp nz,outMem
  inc a
  ld (ARTRIED),a
  call ST_GC
  jr ARROOM
ARFITS:
  ld hl,(RT_CTX+10)
  ld (ARBLOCK),hl
  ld (RT_CTX+10),de
  ld (hl),0
  ld d,h
  ld e,l
  inc de
  ld bc,(ARBYTES)
  dec bc
  ldir
  ld hl,(ARBLOCK)
  ld a,(ARN)
  ld (hl),a
  inc hl
  ld a,(ARSIZE)
  ld (hl),a
  ld c,0
ARHEAD:
  inc hl
  push hl
  call ARSIZEC   ; preserves C
  pop hl
  ld (hl),e
  inc hl
  ld (hl),d
  inc c
  ld a,(ARN)
  cp c
  jr nz,ARHEAD
  ld hl,(ARCELL)
  ld de,(ARBLOCK)
  ld (hl),e
  inc hl
  ld (hl),d
  ret
ARSIZEC:
  ld de,11
  ld a,(ARAUTO)
  or a
  ret nz
  push bc
  call ARSLOTK
  pop bc
  inc de
  ret
ARMUL:
  ld b,h
  ld c,l
  ld hl,0
  ld a,16
ARMLOOP:
  add hl,hl
  ret c
  ex de,hl
  add hl,hl
  ex de,hl
  jr nc,ARMSKIP
  add hl,bc
  ret c
ARMSKIP:
  dec a
  jr nz,ARMLOOP
  ret
ARIQ      EQU   QHOOK
ARBAD:
  ld de,ARBADM
  ld b,ARBADN
  jp rtError
ARREDIM:
  ld de,ARREDM
  ld b,ARREDN
  jp rtError
          DB    9
ARBADM:   DB    "?BAD SUBSCRIPT"
ARBADN    EQU   $-ARBADM
          DB    10
ARREDM:   DB    "?REDIM'D ARRAY"
ARREDN    EQU   $-ARREDM
ARWORD    EQU   FWORK+16
ARCELL    EQU   FWORK+18
ARSLOT    EQU   FWORK+20
ARBLOCK   EQU   FWORK+22
ARACC     EQU   FWORK+24
ARBYTES   EQU   FWORK+26
ARN       EQU   FWORK+28
ARSIZE    EQU   FWORK+29
ARAUTO    EQU   FWORK+30
ARTRIED   EQU   FWORK+31
; The maths functions: SQR, LOG, EXP,
; COS, SIN, TAN, ATN and ^. RND is
; linked separately. These functions
; are built on the f32 operations of the
; binary adapter and the floor. SQR is
; correctly rounded, the series are
; within 4 ULP and ^ loses accuracy as
; y*LOG(x) grows, see differences.md.
; The maths routines follow the loader
; and share these cell numbers.

; The work is done in 4-byte f32 cells
; from MVBASE: eight work cells, then
; the constants. The argument goes into
; VX and the result comes out of VR.
; Most sequences are scripts of 3-byte
; steps, the operation, the destination
; cell and the source cell, which MFRUN
; runs until an FFh byte.

; Every routine here may change the main
; registers. The adapters keep IX, IY
; and the alternates, and so does this
; code. The cells are static, so a call
; must finish before another starts. An
; error goes through GORAIS, which never
; returns.

; Cell numbers in the scripts.

VX        EQU   0
VY        EQU   1
VR        EQU   2
VA        EQU   3
VB        EQU   4
VC        EQU   5
VZ        EQU   6
VS        EQU   7
KONE      EQU   8
KHALF     EQU   9
KTWO      EQU   10
KLOG2E    EQU   11
KLN2HI    EQU   12
KLN2LO    EQU   13
KSQRT2    EQU   14
KTAN15    EQU   15
KSQRT3    EQU   16
KPI6      EQU   17
KPI2      EQU   18
KTWOOPI   EQU   19
KQUART    EQU   20
KFOUR     EQU   21
KMAXEXP   EQU   22
KMINEXP   EQU   23
KP1       EQU   24
KP2       EQU   25
KP3       EQU   26
KPI4M     EQU   27
K64       EQU   28

; Script operations: the first four are
; F32BIN's own numbers.

OADD      EQU   0
OSUB      EQU   1
OMUL      EQU   2
ODIV      EQU   3
OMOV      EQU   4
OFLR      EQU   5

; RND updates the argument at HL.

RN_FN:
  ld (MFDST),hl
  ld de,MVBASE
  ld bc,4
  ldir
  call FRND
  ld hl,MVBASE+4*VR
  ld de,(MFDST)
  ld bc,4
  ldir
  ret
FRND:
  ld hl,(MVBASE+2)
  ld a,l
  and $80
  ld b,a
  ld a,h
  and $7F
  or b
  jr z,MRNDR
  bit 7,h
  jr z,MRNDNZ
  ld hl,MVBASE+3
  ld a,(hl)
  push af
  res 7,(hl)
  ld hl,MVBASE
  ld de,RT_CTX+24
  ld b,4
MRNDS:
  ld a,(hl)
  xor $A5
  ld (de),a
  inc hl
  inc de
  djnz MRNDS
  pop af
  ld (MVBASE+3),a
  jr MRNDNZ
MRNDR:
  ld a,r
  ld b,a         ; retain R bit 7
  add a,15       ; 15 fewer fetches
  xor b
  and $7F
  xor b
  ld hl,RT_CTX+27
  xor (hl)
  ld (hl),a
MRNDNZ:
  ld hl,(RT_CTX+24)
  ld a,h
  or l
  ld hl,(RT_CTX+26)
  or h
  or l
  jr nz,MRNDGO
  ld a,1
  ld (RT_CTX+24),a
MRNDGO:
  ld hl,(RT_CTX+24)
  ld a,(RT_CTX+26)
  ld d,a
  ld e,h
  ld h,l
  ld l,0
  call rShift
  ld hl,(RT_CTX+26)
  srl h
  rr l
  ld de,(RT_CTX+24)
  ld a,l
  xor e
  ld l,a
  ld a,h
  xor d
  ld h,a
  ld (RT_CTX+24),hl
  ld de,(RT_CTX+26)
  call rShift
  ld hl,(RT_CTX+25)
  ld a,(RT_CTX+27)
  ld c,a
  ld b,126
  ld a,c
  or h
  or l
  jr z,MRZERO
MRNORM:
  bit 7,c
  jr nz,MRPACK
  add hl,hl
  rl c
  dec b
  jr MRNORM
MRZERO:
  ld b,0
  ld c,b
MRPACK:
  ld (MVBASE+4*VR),hl
  ld a,c
  and $7F
  srl b
  jr nc,MRP2
  or $80
MRP2:
  ld (MVBASE+4*VR+2),a
  ld a,b
  ld (MVBASE+4*VR+3),a
  ld hl,(MVBASE+2)
  bit 7,h
  ret nz
  ld de,$3F80
  or a
  sbc hl,de
  ret c
  jr nz,rRange
  ld hl,(MVBASE)
  ld a,h
  or l
  ret z
rRange:
  ld hl,MVBASE
  call F32FLO
  ld hl,MVBASE+8
  ld de,MVBASE
  ld a,2
  call F32BIN
  ld hl,MVBASE+8
  call F32FLO
  ld hl,MVBASE+8
  ld de,oneF
  xor a
  jp F32BIN
rShift:
  ld b,5
rSl:
  add hl,hl
  rl e
  rl d
  djnz rSl
  ld bc,(RT_CTX+24)
  ld a,c
  xor l
  ld l,a
  ld a,b
  xor h
  ld h,a
  ld (RT_CTX+24),hl
  ld hl,(RT_CTX+26)
  ld a,l
  xor e
  ld l,a
  ld a,h
  xor d
  ld h,a
  ld (RT_CTX+26),hl
  ret
WD_OP:
  push bc
  push hl
  push de
  ld a,(de)
  ld c,a
  inc de
  ld a,(de)
  ld d,a
  ld e,c
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ld a,b
  cp $E0
  jr nc,WDREL
  cp $AA
  jr z,WDADD
  cp $AB
  jr z,RWDSUB
  cp $AC
  jr z,WDMUL
  cp 175
  jr z,WDAND
  cp $B0
  jr z,WDOR
  cp $DC
  jr z,WDXOR
  ld a,d
  or e
  jr z,WDZERO
  ld a,d
  and e
  inc a
  jr nz,WDDIV
  ld a,h
  xor $80
  or l
  jr z,WDOVF
WDDIV:
  ld a,b
  cp $5C
  jr z,WDIDV
  call I16MOD
  jr RWDPUT
WDIDV:
  call I16IDV
  jr RWDPUT
WDAND:
  call iaBits
  jr RWDPUT
WDOR:
  call iaOr
  jr RWDPUT
WDXOR:
  call iaXor
  jr RWDPUT
WDADD:
  or a
  adc hl,de
  jp pe,WDOVF
  jr RWDPUT
RWDSUB:
  or a
  sbc hl,de
  jp pe,WDOVF
  jr RWDPUT
WDMUL:
  call WDIMUL
  jr c,WDOVF
  jr RWDPUT
WDREL:
  and 7
  ld c,a
  ld a,h
  xor $80
  ld h,a
  ld a,d
  xor $80
  ld d,a
  or a
  sbc hl,de
  ld b,2
  jr z,WDRHAVE
  ld b,4
  jr c,WDRHAVE
  ld b,1
WDRHAVE:
  ld a,c
  and b
  ld hl,0
  jr z,RWDPUT
  dec hl
RWDPUT:
  pop de
  pop de
  pop bc
  ex de,hl
  ld (hl),e
  inc hl
  ld (hl),d
  pop hl
  ret
WDZERO:
  jp DHOOK
WDOVF:
  pop de
  pop hl
  pop bc
  jp promote
WD_F32:
  dec hl
  ld a,(hl)
  inc hl
  cp 2
  ret nz
  push bc
  push de
  push hl
  dec hl
  ld (hl),0
  inc hl
  ld d,h
  ld e,l
  call I16F32
  pop hl
  pop de
  pop bc
  ret
WD_NEG:
  dec hl
  ld a,(hl)
  inc hl
  cp 2
  jr nz,WDNEGF
  ld e,(hl)
  inc hl
  ld d,(hl)
  dec hl
  ld a,d
  xor $80
  or e
  jr z,WDNEGF
  ex de,hl
  call WDNEGHL
  ex de,hl
  ld (hl),e
  inc hl
  ld (hl),d
  ret
WDNEGF:
  call WD_F32
  xor a
  jp F32UNA
WD_NOT:
  dec hl
  ld a,(hl)
  inc hl
  cp 2
  ld a,0
  jp nz,F32LOG
  ld a,(hl)
  cpl
  ld (hl),a
  inc hl
  ld a,(hl)
  cpl
  ld (hl),a
  ret
WDNEGHL   EQU   IMNEG
MFFLOOR   EQU   F32FLO
MFI16     EQU   F32ADR
BZRTEND:
