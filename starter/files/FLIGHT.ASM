; Steer the jet past the drone.
; Stop at Check between bursts.
TEC_SVC   EQU   $BF40
TN_VIDEO  EQU   3
TN_FIND   EQU   13
VDPREG    EQU   16
NAMES     EQU   $1800
TILES     EQU   $0800
SPRITES   EQU   $1B00
SHAPES    EQU   $3800
COLOURS   EQU   $2400

  ORG $100
  call Init
Frame:
  call Fly
Check:
  jr Frame

; Borrow the IM 1 vector for 64
; frames. No Tecos calls with INT
; enabled. Return to LIVE with DI.
Fly:
  di
  ld hl,$38
  ld de,Saved
  ld bc,3
  ldir
  ld a,$C3
  ld ($38),a
  ld hl,Tick
  ld ($39),hl
  im 1
  in a,($BF)     ; Drop old frames.
  ld a,$E2
  out ($BF),a
  ld a,$81
  out ($BF),a
  ld a,64
  ld (Left),a
Again:
  ei
  halt
  call Move
  ld hl,Left
  dec (hl)
  jr nz,Again
  ld a,$C2
  out ($BF),a
  ld a,$81
  out ($BF),a
  ld hl,Saved
  ld de,$38
  ld bc,3
  ldir
  ret

Tick:
  push af
  in a,($BF)     ; Release INT.
  pop af
  reti           ; IFF stays clear.

Saved:    DS    3
Left:     DB    0
Hits:     DB    0

; Row zero, Up and Down active low.
Move:
  ld hl,Actors
  ld a,$FE
  in a,($FE)
  bit 3,a
  jr nz,Down
  ld a,(hl)
  cp 16
  jr c,Drone
  dec (hl)
  jr Drone
Down:
  bit 4,a
  jr nz,Drone
  ld a,(hl)
  cp 150
  jr nc,Drone
  inc (hl)

; The drone catches the jet from
; behind. A hit turns the jet red.
Drone:
  ld hl,Actors+5
  inc (hl)
  ld a,(hl)
  ld (Actors+9),a
  cp 96
  jr nz,Draw
  ld a,(Actors)
  sub 127-15
  cp 31
  ld a,11
  jr nc,Colour
  ld hl,Hits
  inc (hl)
  ld a,8
Colour:
  ld (Actors+3),a
Draw:
  ld hl,SPRITES
  ld de,Actors
  ld bc,13
  jp Write

%INCLUDE "scene.inc"
