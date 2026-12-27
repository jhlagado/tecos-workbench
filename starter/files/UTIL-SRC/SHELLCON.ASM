; SHELL.COM's CON and UNLOAD: the
; console display and the services.
; Included by shell.asm.

; UNLOAD: remove the lowest service. It
; may refuse.

unload:
  call CRLF
  ld b,RES_TOP
  call resCall   ; HL: the current top
  ld b,RES_UNLD
  call resCall
  jp nc,BDONE
  ld de,NoUnload
  jp ERRMSG

resCall:
  di             ; TN_RES requires it
  ld c,TN_RES
  jp TEC_SVC

; CON reports the console, or selects
; TTY, CRT, BAT or UC1. VDP is CRT. GLCD
; and LCD are UC1 on the GLCD or on the
; ROM's LCD. A colon is optional, and
; after CRT or VDP a width in two
; digits. VDP.SVC and GLCD.SVC load from
; SYSTEM when first needed.

con:
  ld de,UseCon
  call args      ; console name
  or a
  jp z,conShow
  ld de,ConNams
  ld b,0         ; TTY is 0

.name:
  push hl
  ld c,4         ; bytes in a record

.match:
  ld a,(de)
  cp ':'
  jr z,conFound  ; a three-letter name
  cp (hl)
  jr nz,.other
  inc hl
  inc de
  dec c
  jr nz,.match
  jr conFound

.other:
  pop hl

.skip:
  inc de         ; to the next record
  dec c
  jr nz,.skip
  inc b
  ld a,b
  cp 7
  jr nz,.name

conBad:
  jp OVBAD

; B is the name's place in ConNams: 0 to
; 3 are the IOBYTE's values, 4 is GLCD,
; 5 VDP and 6 LCD.

conFound:
  pop af
  ld a,(hl)
  cp ':'
  jr nz,.width
  inc hl

.width:
  ld a,(hl)
  cp SPACE
  jr nz,.whole
  call SKIPSP    ; optional width
  or a
  jr z,conSet    ; only blanks
  ld a,b
  and $FB        ; VDP 5 to CRT 1
  dec a
  jr nz,conBad   ; no width for others
  call digit
  ld c,a
  add a,a        ; ten times it
  add a,a
  add a,c
  add a,a
  ld c,a
  call digit
  add a,c
  push af
  call ENDCHK
  call CRLF
  ld b,1         ; ask for CRT, for
  call conAsk    ; VDP.SVC to load
  call needVdp
  pop bc         ; B: the width
  jp c,conNo
  ld de,VDPWID   ; the driver's entry
  add hl,de
  ld a,(hl)
  inc hl
  ld h,(hl)
  ld l,a
  ld a,b
  call jumpHL
  jr nc,conShow1
  call conBack   ; a width it refuses
  ld de,UseCon
  jp ERRMSG

.whole:
  call ENDCHK    ; nothing after a name

conSet:
  call CRLF
  ld a,b
  cp 4
  jr z,.glcd
  jr nc,.more
  call conAsk
  dec b          ; CRT needs VDP.SVC
  jr nz,conShow1
  jr .vdp

.more:
  cp 6
  jr z,.lcd
  ld b,1
  call conAsk

.vdp:
  call needVdp
  jr c,conNo
  jr conShow1

.glcd:
  ld b,3         ; ask for UC1 first
  call conAsk
  ld hl,GlcdSvc
  call need
  jr c,noGlcd
  ld b,0
  jr .uc1

.lcd:
  ld b,1

.uc1:
  ld c,TN_UC1
  call TEC_SVC
  jr conShow1

; The report. Its first output puts the
; choice into effect, and TN_INFO then
; names the display. With none it is the
; IOBYTE's serial name.

conShow:
  call CRLF

conShow1:
  ld de,ConHdr
  call PUTS
  ld c,TN_INFO
  call TEC_SVC
  ld a,4         ; GLCD's record
  bit 2,b        ; HWBGLCD
  jr nz,.print
  inc a          ; VDP's
  bit 6,b        ; HWBVDC
  jr nz,.print
  inc a          ; LCD's
  bit 3,b        ; HWBLCD
  jr nz,.print
  ld a,(IOBYTE)
  and 3

.print:
  add a,a
  add a,a
  ld l,a
  ld h,0
  ld de,ConNams
  add hl,de
  ld b,4

.letter:
  ld a,(hl)
  cp ':'
  jr z,.end      ; a three-letter name
  ld e,a
  call PUTC
  inc hl
  djnz .letter

.end:
  call CRLF
  jp sameRow

; The driver is missing or refused: the
; console as it was. A startup line
; passes quietly.

noGlcd:
  ld de,NoGlcdM
  jr conMiss

conNo:
  ld de,NoVdp

conMiss:
  call conBack
  ld a,(SH_ORG)
  or a
  jp z,ERRMSG
  jp BDONE

; Put B, 0 to 3, in the IOBYTE's CON
; field, keeping the old IOBYTE for
; conBack. Keeps B. Changes A and HL.

conAsk:
  ld hl,IOBYTE
  ld a,(hl)
  ld (ConOld),a
  and $FC
  or b
  ld (hl),a
  ret

conBack:
  ld a,(ConOld)
  ld (IOBYTE),a
  ret

jumpHL:
  jp (hl)

; The next digit of the width.

digit:
  ld a,(hl)
  inc hl
  sub '0'
  cp 10
  jp nc,conBad
  ret

; The service whose name and type are at
; HL: found, or loaded from SYSTEM. NC:
; HL is its entry table. Carry: absent
; or refused.

needVdp:
  ld hl,VdpSvc

need:
  push hl
  call .find
  pop de         ; the name
  ret nc         ; HL: its table
  push de
  ex de,hl
  ld de,CFCB
  ld a,(SH_SYS)
  ld (de),a
  inc de
  ld bc,11
  ldir
  xor a
  ld b,24

.zero:
  ld (de),a
  inc de
  djnz .zero
  ld de,CFCB
  ld hl,STKTOP   ; above our memory
  ld b,RES_LOAD
  call resCall
  pop hl
  ret c

.find:
  ex de,hl
  ld hl,11       ; past the name
  add hl,de
  ld b,(hl)      ; the version needed
  ld c,TN_FIND
  jp TEC_SVC

VdpSvc:   DB    "VDP     SVC"
          DB    VDPWVER
GlcdSvc:  DB    "GLCD    SVC"
          DB    1
UseCon:   DB    "CON display [width]$"
NoVdp:    DB    "VDP unavailable$"
NoGlcdM:  DB    "GLCD unavailable$"
NoUnload: DB    "Cannot unload$"
ConHdr:   DB    "CON: $"

ConNams:
  DB "TTY:CRT:"
  DB "BAT:UC1:"
  DB "GLCDVDP:"
  DB "LCD:"
