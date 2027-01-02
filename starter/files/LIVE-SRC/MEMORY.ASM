; The VDP's Memory page and typing in
; Memory and Text on both displays.

; Draw rows of eight bytes in hex and
; text from row A, up to row 21. Z is
; set for Stack, which starts at SP.
; Memory reverses the selected byte's
; pair and character.

vDump:
  ld hl,(LcdOff)
  ld a,2

.top:
  push hl
  ld hl,DumpHdr
  call vLabel
  pop hl

.row:
  inc a
  push af
  call vEmpty
  call lcdW
  inc de
  push hl
  ld b,8

.hex:
  ld a,(hl)
  inc hl
  call lcdHex
  djnz .hex
  pop hl
  inc de
  ld b,8

.text:
  ld a,(hl)
  inc hl
  call putText
  djnz .text

; The page is under 256 bytes long, so
; the low byte finds the selection.

  ld a,(MmCur)
  sub l          ; HL is past the row.
  cp -8 & 255
  jr c,.show
  push hl
  ld c,a         ; BC from -8 to -1, as
  dec b          ; B was zero.
  ld hl,VLine+30
  add hl,bc
  set 7,(hl)
  ld hl,VLine+21
  add hl,bc
  add hl,bc
  ld a,(MmPend)
  or a
  jr z,.pair
  ex de,hl       ; The first digit.
  call lcdDigit
  ex de,hl
  ld (hl),'_'
  dec hl

.pair:
  set 7,(hl)
  inc hl
  set 7,(hl)
  pop hl

.show:
  pop af
  call vWrite
  cp 21
  jr nz,.row
  ret

; On the VDP a digit or a character
; starts an edit without Enter. B holds
; the key's modifiers and C the key.

memType:
  ld a,b
  and KM_CTRL+KM_FN
  jp nz,lcdStop  ; It may have ended an
                 ; edit.
  ld a,(LcdView)
  cp V_MEM
  ret c
  call whyA
  ret nz
  ld a,c
  ld c,b
  jr memKey

; Each two hex digits write a byte at
; the cursor and move on. In Text each
; character does. Arrows and chords end
; the edit and then act. Other keys end
; it and drop a lone digit. Only the
; program's memory, 0100h up to the
; Debugger, is writable.

memEdit:
  ld hl,1
  ld (MmEdit),hl ; Clear MmPend too.

memDraw:
  call lcdStop
  call keyNext

memKey:
  ld b,a
  ld a,c
  and KM_CTRL+KM_FN
  ld a,b
  jr nz,.act
  cp K_RIGHT+1
  jr c,.act
  cp K_ESC
  jr z,.done
  call isText
  ld a,b
  jr z,.text
  call keyHex
  jr c,.done
  ld hl,MmPend
  rld            ; A is 1 after the
  ld a,(hl)      ; second digit.
  jr nz,.write
  set 4,(hl)     ; Mark the first.
  jr memDraw

.act:
  ld hl,keyGot
  jr .end

.text:
  call keyAscii
  jr c,.done

.write:
  ld c,a
  xor a
  ld (MmPend),a
  call memCur
  call outside
  jr c,.refuse
  ld (Change),a  ; A is H, not 0
  ld (hl),c
  inc hl
  call outside
  jr c,memDraw   ; Stay on the last byte.
  ld (MmCur),hl
  jr memDraw

.refuse:
  call noWrite
  jr memDraw

.done:
  ld hl,lcdStop

.end:
  push hl
  ld hl,0
  ld (MmEdit),hl ; And MmPend.
  ret            ; A and C keep the key.
