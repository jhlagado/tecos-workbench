; Report without entering a draft.
; Clear carry so paste returns to fit.

tooLong:
  ld a,11        ; past the draft limit
  call edErr
  or a           ; paste returns to fit
  ret

; The message, the string at HL.

msgStr:
  push hl
  call msgOpen
  pop hl
  call puts
  jr msgClose

; Make the message by putc, to msgClose.

msgOpen:
  ld hl,VwMsg
  ld b,20
  call blankB
  ld (LcdEnd),hl
  ld hl,VwMsg
  ld (LcdOut),hl
  xor a
  ld (LcdSkip),a
  ret

msgClose:
  ld a,1
  ld (VwMsgOn),a
  ret

%INCLUDE "edkeys.asm"
