; Receive CRC packets. The caller
; supplies save (commit Data), tick
; (count a record) and finish (close
; and publish before the final ACK).

receive:
  call resetTry
  ld c,'C'
.ask:
  call exchange
  jr c,.bad
  cp EOT
  jr nz,.header

; A damaged SOH can look like EOT.
; Require two isolated EOTs, with a
; NAK between. A sender still holding
; data can answer with its next SOH.
  call quiet
  jr nc,.bad
  ld c,NAK
  call exchange
  jr c,.bad
  cp EOT
  jr nz,.header
  call quiet
  jp c,finish
  jr .bad

.header:
  cp SOH
  jr nz,.bad
  ld hl,Number
  ld b,132       ; pair, data, CRC
.read:
  call getByte
  jr c,.bad
  ld (hl),a
  inc hl
  call keys
  djnz .read

  ld hl,(Number)
  ld a,h
  xor l
  inc a
  jr nz,.bad
  call crc
  ld a,(de)      ; DE now at Check
  cp h
  jr nz,.bad
  inc de
  ld a,(de)
  cp l
  jr nz,.bad

  ld a,(Number)
  ld hl,Seq
  cp (hl)
  jr z,.new
  inc a
  cp (hl)        ; lost ACK?
  jr nz,.order
  ld a,(Started)
  or a           ; no initial block 0
  jr z,.order
  call retry
  jr .ack
.new:
  call save
  call tick
  call resetTry
.ack:
  call keys
  ld c,ACK
  jr .ask

; Discard the entire damaged frame.
; Bound even continuous line noise.
.bad:
  call retry
  ld hl,1030
.more:
  call quiet
  jr c,.again
  call keys
  dec hl
  ld a,h
  or l
  jr nz,.more
  jp timedOut
.again:
  ld a,(Started)
  or a
  ld c,'C'       ; keep CRC mode
  jr z,.back
  ld c,NAK
.back:
  jp .ask
.order:
  ld hl,Order
  jp stop

; The file is already published.
; Re-ACK a repeated EOT for two
; timeout periods. Ignore other input.
lastAck:
  xor a
  ld (Matrix),a
  ld b,3
.next:
  ld c,ACK
  push bc
  call turn
  pop bc
  call getByte
  jr nc,.test
  call getByte
  ret c
.test:
  cp EOT
  ret nz
  djnz .next
  ret
