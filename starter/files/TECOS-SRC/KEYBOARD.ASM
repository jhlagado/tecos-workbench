; Matrix keys for VDP and GLCD. The
; console polls port FEh by row. Key k
; is row k/8, bit k%8. One low address
; bit in the high byte picks the row.
; Keys 0-2 are Shift, Ctrl and Fn. Key 7
; toggles Caps Lock. Fn+1 to Fn+9 and
; Fn+0 send xterm's F1 to F10; Fn with
; an arrow sends Page Up, Page Down,
; Home and End, and Shift or Ctrl or
; both modify the arrow. Ctrl-Shift-S
; sends CSI 115;6u. Shift with Tab sends
; back-tab, ESC [ Z. Fn gives } with the
; key after Z, ] with period, ` with
; quote, ~ with backslash. Only plain
; arrows repeat.

; Poll up to eight rows for a new key.
; Starts at KBMASK. NZ ends the poll:
; RXCHAR ready and RXFULL set.
; Z: none ready. Disabled: A = 0.
; CDMTX in CONDEV enables scanning.
; Requires RXFULL = 0.
; Clobbers AF, BC, DE and HL.

KBPOLL:
  ld a,(CONDEV)
  and CDMTX
  ret z          ; keyboard absent
  ld l,8

KBPL:
  push hl
  call KBSTEP
  pop hl
  ret nz         ; key ready
  dec l
  jr nz,KBPL
  ret            ; Z from count

; Scan one KBMASK row. KBE/KBD hold the
; last two pressed keys. Evaluate after
; row 7. NZ: RXCHAR ready and RXFULL
; set. Z: none ready.
; Requires RXFULL = 0. Clobbers AF, BC,
; DE and HL.

KBSTEP:
  ld hl,KBMASK
  ld b,(hl)      ; Active-low row mask
  ld c,$FE       ; Keyboard port
  in a,(c)       ; Pressed bits low
  cpl
  jr z,KBSNEXT   ; Z from IN: raw 00h
  ld d,a
  inc hl
  ld a,(hl)      ; KBBASE: first key

KBSBIT:
  srl d          ; lowest bit first
  jr nc,KBSN
  ld hl,(KBE)    ; KBD follows KBE
  ; Prior keys 0 then 1 mean Shift
  ; and Ctrl. Fold the pair into FEh.
  ld b,a
  ld a,l
  dec a
  or h
  ld a,b
  jr nz,KBSingle
  ld l,$FE
KBSingle:
  ld h,l         ; the prior key to KBD
  ld l,a         ; the new one to KBE
  ld (KBE),hl

KBSN:
  inc a
  inc d          ; any bits left?
  dec d
  jr nz,KBSBIT
  ld hl,KBMASK

KBSNEXT:
  rlc (hl)
  inc hl
  ld a,(hl)
  add a,8        ; eight keys per row
  and $38        ; wrap after row 7
  ld (hl),a
  jr z,KBEVAL
  xor a
  ret

KBEVAL:
  ld hl,(KBE)    ; L: last, H: prior
  ld de,$FFFF    ; clear for next scan
  ld (KBE),de
  ex de,hl       ; E: last, D: prior
  ld a,e
  ld hl,KBLAST   ; previous scan's key
  cp (hl)
  jr z,KBHeld
  ld (hl),a      ; record releases too
  ld hl,0
  ld (KBSTR),hl  ; cancel old repeat
  inc a
  ret z          ; nothing pressed
  ld a,d
  add a,2        ; FE,FF,0..2 -> 0..4
  jr z,KBPair
  cp 5
  jr c,KBMOD
KBNone1:
  xor a
  ret

; Plain arrows use ROM tails. Reuse
; KBSTR for a complete-scan countdown.
; A modified tail starts with "[1",
; outside the count range. A modifier
; cancels until a fresh press.

KBHeld:
  ld a,d
  inc a
  jr nz,KBCancel
  ld hl,(KBSTR)
  ld a,h
  cp 3
  jr nc,KBNone1  ; modified tail
  or l
  ret z          ; disarmed
  dec hl
  ld a,h
  or l
  jr z,KBRepeat
  ld (KBSTR),hl
  xor a
  ret

KBCancel:
  ld hl,0
  ld (KBSTR),hl
  xor a
  ret

KBRepeat:
  ld hl,95       ; about 50 ms
  ld a,e
  sub 3
  cp 4
  jr nc,KBCancel
  ld b,a
  xor a
  jr KBArm

KBPair:
  ld a,e
  cp $36         ; S: CSI 115;6u
  ld b,20
  jr z,KBTAILN
  cp 7
  jr nc,KBNone1

KBMOD:
  ld a,e
  sub 3
  jr c,KBNone1   ; modifier only
  cp 4
  jp z,KBCAPS
  jr nc,KBNOARR
  ld b,a         ; arrow index 0..3
  ld a,d
  inc a
  jr nz,KBModArr
  ld hl,660      ; about 350 ms at 4 MHz
KBArm:
  ld (KBSTR),hl
  jr KBArrow
KBModArr:
  cp 3
  jr nz,KBExt
  ld a,4         ; Fn
KBArrow:
  add a,b
  inc a
  ld b,a
  jr KBTAILN

; Form [1;mX in one shared buffer.
KBExt:
  ld c,'6'       ; Ctrl-Shift
  jr nc,KBMake
  ld c,'5'       ; Ctrl
  dec a
  jr nz,KBMake
  ld c,'2'       ; Shift
KBMake:
  ld hl,KBTAILS+1
  ld a,b
  add a,a
  call KBIDX
  ld hl,KBSTR+4
  ld (hl),a
  dec hl
  ld (hl),c
  dec hl
  ld (hl),';'
  dec hl
  ld (hl),'1'
  dec hl
  ld (hl),'['
  ld (KBTP),hl
  ld a,5
  jr KBSend

; Queue tail B (1 the first) of KBTAILS
; and send ESC. CINTAKE gives the tail
; after it. A tail ends at its first
; byte from 40h after the first.

KBTAILN:
  ld hl,KBTAILS

KBSEEK:
  ld (KBTP),hl
  ld c,1

KBSEEK1:
  inc hl
  inc c
  ld a,(hl)
  cp '@'
  jr c,KBSEEK1   ; C: the tail's length
  inc hl
  djnz KBSEEK
  ld a,c
KBSend:
  ld (KBTN),a
  ld a,$1B       ; deliver ESC now
  jr KBDELIV

KBNOARR:
  cp 6           ; Tab?
  jr nz,KBNOTAB
  inc d
  dec d          ; Z: Shift, back-tab
  ld b,19        ; tail 19: [Z
  jr z,KBTAILN

KBNOTAB:
  ld a,d
  cp 2           ; Fn held?
  jr nz,KBPLAIN
  ld a,e
  sub $13        ; digit keys 13h-1Ch
  cp 10
  jr nc,KBFNKEY  ; Fn with another key
  add a,9        ; past eight arrows
  ld b,a
  jr KBTAILN

; Fn with the key after Z, period, quote
; or backslash: the four characters the
; plain and shifted keys lack.

KBFNKEY:
  ld hl,KBFN
  ld b,4

KBFNL:
  ld a,e
  cp (hl)
  inc hl         ; keeps Z from compare
  ld a,(hl)      ; its character
  jr z,KBDELIV
  inc hl
  djnz KBFNL
  xor a          ; Fn+Enter is Enter
  jr KBSave

KBPLAIN:
; A single key has no pending tail.
; Keep its modifier through release.
  ld a,d
  inc a          ; 0 plain, 1 Shift,
KBSave:
  ld (KBSTR+4),a ; 2 Ctrl
  call KBASCII

KBDELIV:
  ld (RXCHAR),a  ; publish the key
  ld a,$FF
  ld (RXFULL),a
  or a           ; NZ: key ready
  ret

KBCAPS:
  ld hl,LATCHV
  ld a,(hl)
  xor $80        ; Caps bit and LED
  ld (hl),a
  out (SYSLAT),a
  xor a          ; Z: no character
  ret

; Translate key E to ASCII in A.
; D: FFh none, 0 Shift, 1 Ctrl, 2 Fn.
; Letters use Ctrl first, then Shift or
; Caps Lock in LATCHV bit 7.
; Clobbers F, B, C and HL.

KBASCII:
  ld a,e
  ld hl,KBSPEC
  ld b,5

KBSP:
  cp (hl)
  inc hl         ; keeps Z from compare
  jr z,KBSPHIT
  inc hl         ; skip the two values
  inc hl
  djnz KBSP
  cp $0F         ; ordinary keys
  ret c          ; 03h-0Eh: controls
  cp $21
  jr nc,KBALPHA
  add a,$1D      ; digits/punct 2Ch-3Dh
  inc d
  dec d          ; Z: Shift (D=0)
  ret nz         ; plain character
  sub $2C        ; index into KBSHIFT
  ld hl,KBSHIFT
  jr KBIDX

KBSPHIT:
  ld a,(hl)
  inc hl         ; then shifted value
  inc d
  dec d          ; Z: Shift (D=0)
  ret nz         ; plain unless Shift
  ld a,(hl)
  ret

KBALPHA:
  cp $24
  ret c          ; 21h-23h unchanged
  add a,$3D      ; 24h-3Dh: a to z
  ld c,a
  ld a,d
  dec a          ; Z: Ctrl (D=1)
  jr nz,KBNOCTL
  ld a,c         ; Ctrl makes 01h-1Ah
  and $1F
  ret

KBNOCTL:
  inc a          ; D again, Z: Shift
  ld a,c
  jr z,KBUPPER
  ld hl,LATCHV
  bit 7,(hl)
  ret z

KBUPPER:
  sub $20
  ret

; Return A = the byte at HL+A, in any
; page. Changes F and HL.

KBIDX:
  add a,l
  ld l,a
  jr nc,KBIDX1   ; handle page carry
  inc h

KBIDX1:
  ld a,(hl)
  ret
