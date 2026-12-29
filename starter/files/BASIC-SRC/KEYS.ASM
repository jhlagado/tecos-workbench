edEsc:
  xor a
  ld (KeyArg),a
  call edMore
  cp '['
  jr z,edCSI
  cp 'O'
  jp nz,pEscape
  call edMore
  cp 'P'
  jp z,edHelp
  jr edFinal
edCSI:
  call edMore
  cp '@'
  jr nc,edFinal
  cp '1'
  jr z,edMod
  cp '2'
  jr z,edFn9
  jr edIgnore

; Recognise modified arrows and the
; longer F5 and Save As sequences.
edMod:
  call edMore
  cp '1'
  jr z,edSavKey
  cp '5'
  jr z,edFn5
  cp ';'
  jr nz,edIgnore
  call edMore
  cp '2'
  jr z,edModOk
  cp '5'
  jr z,edModOk
  cp '6'
  jr nz,edIgnore
edModOk:
  sub '0'
  ld (KeyArg),a
  call edMore
edFinal:
  cp 'A'
  jr c,edIgnore
  ld (NavKey),a
  jp edArrow
edIgnore:
  cp '@'
  jp nc,pEscape
  call edMore
  jr edIgnore

; Ctrl-Shift-S is CSI 115;6u.
; CSI 11~ is F1.
edSavKey:
  call edMore
  cp '~'
  jp z,edHelp
  ld hl,edSavSeq
  jr edSavChk
edSavLp:
  push hl
  call edMore
  pop hl
edSavChk:
  cp (hl)
  jr nz,edIgnore
  inc hl
  ld a,(hl)
  or a
  jr nz,edSavLp
  jp edSavAs
edSavSeq: DB    "5;6u",0

; F5 and F9 commit a changed row.
; F10 uses the normal quit question.

edFn9:
  call edMore
  cp '1'
  jr z,edFn10
  cp '0'
  jr nz,edIgnore
  ld de,bcLaunch
  jr edFnEnd
edFn5:
  ld de,pRun
edFnEnd:
  push de
  call edMore
  pop de
  cp '~'
  jr nz,edIgnore
  call pWantEnd
  push de
  jp pFlush
edFn10:
  call edMore
  cp '~'
  jr nz,edIgnore
  jp edQuit
