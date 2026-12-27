; 4 MHz, 4800 baud, 8N2. The BIOS
; punch takes C. Poll RX ourselves so
; silence and keyboard abort can end
; a wait. Keep interrupts off while
; listening. Warm boot restores state.

PUNCH     EQU   $BF12
SOH       EQU   1
EOT       EQU   4
ACK       EQU   6
NAK       EQU   21
CAN       EQU   24

; Esc (key 12) or Ctrl+C (1 and 38).
; Preserve BC, DE and HL.

keys:
  ld a,(Matrix)
  or a
  ret z
  ld a,$FD
  in a,($FE)
  bit 4,a
  ld a,12
  jr z,.stop
  ld a,$FE
  in a,($FE)
  bit 1,a
  ret nz
  ld a,$EF
  in a,($FE)
  bit 6,a
  ret nz
  ld a,38
.stop:
  ld (KBLAST),a
  jp abort

; Return A raw, carry on timeout.
; Preserve HL and B for packet loops.
; 384 x 256 polls at 46 T, plus keys.
quiet:
  ld de,12       ; about 36 ms
  jr listen
getByte:
  ld de,384
listen:
  push bc
  ld b,0
.wait:
  in a,(0)
  in a,(3)
  rlca
  jr nc,.start
  djnz .wait
  call keys
  dec de
  ld a,d
  or e
  jr nz,.wait
  pop bc
  scf
  ret

; Centre bit 0 across polling phases.
; Subsequent samples
; are 38 + 50 * 16 = 838 T apart.
.start:
  ld d,72
.half:
  dec d
  jr nz,.half
  ld b,8
.bit:
  in a,(3)
  rlca
  rr c
  ld d,50
.delay:
  dec d
  jr nz,.delay
  djnz .bit
  ld a,c
  pop bc
  or a
  ret

; The ROM punch returns after both
; stop bits. For the byte before a
; reply, use its 833 T loop locally.
; Leave TX high and listen as soon
; as the first stop bit starts.
turn:
  ld e,c
  ld b,9
  or a
.bit:
  sbc a,a
  and $40
  out (1),a
  nop
  ld d,49
.delay:
  dec d
  jr nz,.delay
  rr e
  djnz .bit
  ld a,$40
  out (1),a
  ret

exchange:
  call turn

; CAN CAN only between packets.
reply:
  call getByte
  ret c
  cp CAN
  jr z,.can
  or a
  ret
.can:
  call getByte
  ret c
  cp CAN
  jp z,cancel
  scf
  ret

; CRC-16/XMODEM of Data in HL.
; Polynomial 1021h, initial zero.
crc:
  ld hl,0
  ld de,Data
  ld b,128
.next:
  ld a,(de)
  inc de
  xor h
  ld h,a
  ld c,8
.bit:
  add hl,hl
  jr nc,.skip
  ld a,h
  xor $10
  ld h,a
  ld a,l
  xor $21
  ld l,a
.skip:
  dec c
  jr nz,.bit
  djnz .next
  ret

resetTry:
  ld a,10
  ld (Tries),a
  ret

retry:
  ld hl,Tries
  dec (hl)
  ret nz
timedOut:
  ld hl,Timeout
  jp stop
