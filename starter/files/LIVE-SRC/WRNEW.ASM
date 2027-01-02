; Create NAME.$$$. Carry on failure.

wrOpen:
  call wrFinish
  ret c          ; keep the only copy
  ld de,WrFcb
  ld hl,TmpType
  call mkFcb
  ld c,F_DEL
  call fKeep
  ld c,F_MAKE
  call fKeep
  scf
  ret z
  or a
  ret

; BC points to the next full record.

wrRec:

; BDOS advances CR and the extent.

  ld d,b
  ld e,c
  ld c,F_DMA
  call BDOS
  ld de,WrFcb
  ld c,F_WRITE
  call BDOS
  neg            ; carry on error
  ret
