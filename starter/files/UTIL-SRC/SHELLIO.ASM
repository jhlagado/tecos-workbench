; SHELL.COM's input and output: the
; prompt and console helpers. Included
; by shell.asm.

; Past spaces at HL. A is the byte.

SKIPSP:
  ld a,(hl)      ; the byte
  cp SPACE
  ret nz         ; not a space
  inc hl         ; past it
  jr SKIPSP

; The prompt: the drive at 0004h, its
; volume and >. The mask keeps it right
; on a ROM that leaves a user there.

PROMPT:
  ld a,(CURDSK)  ; 0004h: the drive
  and $0F        ; without the user
  ld e,a
  call PDRIVE
  ld e,'>'       ; then >

; E through BDOS 2, keeping BC and HL.

PUTC:
  push bc
  push hl        ; both kept over BDOS
  ld c,2         ; 2: output E
  call BDOS
  pop hl
  pop bc
  ret

; Drive E, 0 for A, and its volume.

PDRIVE:
  ld c,TN_PRMPT
  jp TEC_SVC

; CR and LF. Keeps BC and HL.

CRLF:
  ld e,CR        ; a carriage return
  call PUTC
  ld e,LF        ; then a line feed
  jr PUTC

; The dollar-ended string at DE.

PUTS:
  ld c,9         ; 9: output to $
  jp BDOS

; The zero-ended text at HL.

PUTZ:
  ld a,(hl)
  or a
  ret z
  call putA
  inc hl
  jr PUTZ

; DMA at 0080h.

SETDMA:
  ld de,DEFDMA
  ld c,26        ; 26: set the DMA
  jp BDOS

; Tail jumps reuse the caller's return.

putSp:
  ld e,SPACE
  jp PUTC

putA:
  ld e,a
  jp PUTC

putDot:
  ld e,'.'
  jp PUTC

code0:
  ld de,0
  jp setCode

putCls:
  ld de,ClsMsg
  jp PUTS

svcInfo:
  ld c,TN_INFO
  jp TEC_SVC
