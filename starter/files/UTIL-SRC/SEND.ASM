; Fetch supplies Data, carry at EOF.
; Retain the whole packet for retry.

send:
  call resetTry
.wait:
  call reply
  jr c,.late
  cp 'C'
  jr z,.mode
  cp NAK
  jr z,.mode
.late:
  call retry
  jr .wait
.mode:
  ld (Mode),a
.next:
  call resetTry
  call keys
  call fetch
  jr c,.end
  ld a,(Seq)
  ld (Number),a
  cpl
  ld (Number+1),a
  ld a,(Mode)
  cp NAK
  jr z,.sum
  call crc
  ld a,h
  ld (de),a
  inc de
  ld a,l
  ld (de),a
  jr .packet
.sum:
  ld hl,Data
  ld b,128
  xor a
.add:
  add a,(hl)
  inc hl
  djnz .add
  ld (hl),a

.packet:
  ld a,(Mode)
  cp NAK
  ld b,131
  jr z,.begin
  inc b
.begin:
  ld hl,Header
.out:
  call keys
  ld c,(hl)
  inc hl
  push bc
  call PUNCH
  pop bc
  djnz .out
  ld c,(hl)
  call exchange
  jr c,.again
  cp ACK
  jr nz,.again
  call tick
  jr .next
.again:
  call retry
  jr .packet
.end:
  call keys
  ld c,EOT
  call exchange
  jr c,.repeat
  cp ACK
  jp z,success
.repeat:
  call retry
  jr .end
