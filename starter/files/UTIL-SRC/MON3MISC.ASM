; The rest of the RST 10h calls: names,
; numbers, dumps, the latch and others.

; Call 0, softwareID: HL at "MON3.1G".

softId:
  ld hl,RomSig
  ret

; Call 1, versionID: HL at MON-3's own
; release, with its numbers in BC and
; DE as MON-3 gives them.

verId:
  ld hl,Release  ; "2025.16"
  ld bc,$07E9    ; 2025
  ld de,$0016    ; 16
  ret

; Call 5, regAToASCII: A as two hex
; digits, the high in H, the low in L
; and A.

aToAscii:
  push af
  rrca
  rrca
  rrca
  rrca           ; the high digit
  call hexChar
  ld h,a
  pop af
  call hexChar   ; the low digit
  ld l,a
  ret

; Call 6, ASCIItoSegment: A as a digit's
; segments, 0 outside 20h-7Fh. Keeps
; HL. As in MON-3, F is that of adding
; A-20h to 4Fh, its table's place in
; its page, and 7Fh reads the byte
; after the table.

ascToSeg:
  sub $20
  jr c,.none     ; below the space
  cp $60
  jr c,.lookup   ; in the table

.none:
  xor a          ; none
  ret

.lookup:
  push hl
  add a,$4F      ; F as MON-3 makes it
  push af
  ld hl,AscSegs-$4F
  add a,l        ; the entry's address
  ld l,a
  adc a,h        ; with the carry
  sub l
  ld h,a
  ld a,(hl)      ; the segments
  pop hl         ; L: that F
  ld h,a
  push hl
  pop af         ; the entry, that F
  pop hl
  ret

; MON-3's segments for 20h to 7Eh, and
; the byte it reads for 7Fh.

AscSegs:
  DB $00,$18,$0A,$EE,$A7,$5C,$2C,$02
  DB $83,$89,$A3,$46,$40,$04,$10,$4C
  DB $EB,$28,$CD,$AD,$2E,$A7,$E7,$29
  DB $EF,$AF,$81,$A1,$07,$84,$0D,$5D
  DB $ED,$6F,$E6,$C3,$EC,$C7,$47,$E3
  DB $6E,$42,$E8,$67,$C2,$61,$6B,$EB
  DB $4F,$8F,$4B,$A7,$C6,$EA,$EA,$8A
  DB $6E,$AE,$CD,$C3,$26,$A9,$0B,$80
  DB $08,$ED,$E6,$C4,$EC,$CF,$47,$AF
  DB $66,$40,$A0,$67,$42,$60,$64,$E4
  DB $4F,$2F,$44,$A7,$C6,$E0,$E0,$60
  DB $6E,$AE,$CD,$2C,$42,$46,$01,$4F

; Call 29, genDataDump: "AAAA: xx ...",0
; at DE for B bytes from HL. DE ends at
; the zero, HL past the bytes.

dataDump:
  push bc
  call hlToStr   ; the address
  ld a,':'
  ld (de),a
  inc de

.byte:
  ld a,' '
  ld (de),a      ; a space
  inc de
  ld a,(hl)
  call aToStr    ; and the byte
  inc hl
  djnz .byte
  xor a
  ld (de),a      ; the end
  pop bc
  ret

; Call 30, checkStartEnd: HL at START
; and END. HL = START, BC = END-START+1,
; carry if END is below START.
; Clobbers DE.

startEnd:
  ld e,(hl)
  inc hl
  ld d,(hl)      ; DE = START
  inc hl
  ld c,(hl)
  inc hl
  ld h,(hl)
  ld l,c         ; HL = END
  or a
  sbc hl,de      ; carry: END below
  ld c,l
  ld b,h
  inc bc         ; the length
  ex de,hl
  ret

; Call 38, getShadow: A = (SYS_MODE AND
; 01h) XOR 01h, 0 in a session.

getShad:
  ld a,(SYS_MODE)
  and $01        ; the overlay bit
  xor $01        ; active low
  ret

; Call 39, getProtect: A = PROT_MODE.

getProt:
  ld a,(PROTMODE)
  ret

; Call 40, getExpand: A = SYS_MODE AND
; 04h, 0 in a session.

getExpnd:
  ld a,(SYS_MODE)
  and $04
  ret

; Call 41, setCaps: CAPS_LOCK = A AND
; 80h, and SYS_MODE's bit 7 with it.
; A = SYS_MODE. The latch takes it as
; GO does.

setCaps:
  push bc
  and $80
  ld (CAPSLOCK),a
  ld b,a         ; the new bit
  ld a,(SYS_MODE)
  and $7F        ; the old one out

; SYS_MODE = A OR B, and the latch.

setMode:
  or b
  call setLatch
  pop bc
  ret

; Call 43, setProtect: PROT_MODE = A AND
; 02h, and SYS_MODE's bit 1 with it, in
; the latch at once, as in MON-3.

setProt:
  push bc
  and $02
  ld (PROTMODE),a
  ld b,a         ; the new bit
  ld a,(SYS_MODE)
  and $FD        ; the old one out
  jr setMode

; Call 46, RTCAPI, not built: carry and
; A = B, as MON-3 answers a function it
; does not have. No port is touched.

rtcApi:
  ld a,b
  cp 19          ; MON-3's count
  scf
  ret

; Call 49, random: MON-3's generator.
; RNG_SEED and B the new seed, A the
; seed plus R. Clobbers B.

random:
  ld a,(RND_SEED)
  ld b,a
  sla b
  sbc a,a        ; FFh if bit 7 was set
  and $5F
  xor b
  ld (RND_SEED),a   ; the new seed
  ld b,a
  ld a,r
  add a,b
  ret

; Call 55, LCDConfirm: the question on a
; clear LCD, then a key. Z if it is C.
; Clobbers B and HL.

confirm:
  ld hl,MsgConf
  ld b,$01       ; clear the LCD
  call cmdToLcd
  call strToLcd
  rst $08        ; a key
  cp $0C         ; C?
  ret

MsgConf: DB "Press 'C' to Confirm",0

; Call 56, getGLCDTerm: A = GLCD_TERM,
; 0 until the GLCD terminal is built.

getGTerm:
  ld a,(GLCD_TRM)
  ret
