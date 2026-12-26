MASKA:
  ld b,a         ; drive shift count
  ld hl,1        ; drive A bit
  or a
  ret z          ; drive 0: no shift

MASKLOOP:
  add hl,hl
  djnz MASKLOOP
  ret

; RONZ returns NZ when CURDRV is
; read-only in ROVEC, using VTEST. CHKRO
; returns only when writable. Otherwise
; enter BDERR with ERRRO and error 2.
; The internal caller is not resumed,
; including under returned-error policy.
; Changes AF/B/DE/HL.

RONZ:
  ld de,(ROVEC)  ; software/mount R/O
  jr VTEST       ; VTEST preserves DE

CHKRO:
  call RONZ
  ret z
  ld hl,ERRRO
  ld b,2         ; error 2: drive R/O
  jr BDERR

; End the function through BDERR with
; HL=ERRSEL and B=4. Error policy
; chooses return to the program or
; abort. The internal caller is not
; resumed.

SELFAIL:
  ld hl,ERRSEL
  ld b,4         ; error 4: select
  jr BDERR
