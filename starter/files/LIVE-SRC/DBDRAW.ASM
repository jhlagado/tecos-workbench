CdRows    EQU   SESSION+487
CdLast    EQU   3

; The custom marks combine a breakpoint
; dot and a PC bar.

LCDCMD    EQU   $04
LCDDAT    EQU   $84

; Code follows PC until the selection
; moves. Each row has one marker, four
; address digits, a selection gutter,
; thirteen instruction cells and a flag.

codeDraw:
  call lcdClear

lcdCode:
  ld hl,(CdTop)
  ld a,(CdFree)
  inc a
  jr nz,.normal
  call cdHead
  ld (LsAt),hl
  ld a,1
  ld (CdLine),a
  ld b,a
  jr nz,.address
  jr .row

.normal:
  ld (LsAt),hl
  xor a
  ld (CdLine),a  ; The screen row.
  ld b,a         ; Skip the definition.

.row:
  call cdLabel   ; A label's row first,
                 ; with labels.

.address:
  ld a,b
  add a,a
  ld hl,CdRows
  call addA
  ld de,(LsAt)
  ld (hl),e      ; The row's address.
  inc hl
  ld (hl),d
  ld a,(CdLine)
  push de
  call cdAddr    ; Its bounded
                 ; instruction field.
  ex (sp),hl     ; The address.
  ld c,' '
  call cpPc
  jr nz,.bp
  ld c,4         ; PC's bar.

.bp:
  call bpHas
  jr c,.put
  res 5,c        ; No blank:
  inc c
  inc c          ; a breakpoint's dot.

.put:
  pop de
  ld a,c
  ld (de),a
  call cdW       ; DE at the selection
                 ; gutter.
  xor a
  ld (LcdClip),a
  ld c,a         ; Not the selection.
  ld a,(CdSel)
  cp b
  ld a,c
  jr nz,.skip
  ld a,(CdLine)
  ld (CdSelR),a
  ld a,'>'
  ld (de),a
  inc c          ; The selection.
  ld a,(CdHoff)

.skip:
  ld (LcdSkip),a
  push bc
  call cdMixed   ; code or data
  call lcdDone
  pop bc
  dec c
  jr nz,.next
  ld a,(LcdClip)
  ld (CdClip),a  ; Whether Right can
                 ; show more.

.next:
  inc b
  ld hl,CdLine
  inc (hl)
  ld a,(hl)
  cp 4
  jr nz,.row
  ld a,b
  ld (CdCnt),a   ; The instructions
                 ; shown.
  dec a
  ld hl,CdSel
  cp (hl)
  jr nc,.follow
  ld (hl),a      ; Past the last one
                 ; shown.

.again:
  jp codeDraw

; Following PC: select it, or start at
; it.

.follow:
  ld a,(CdFree)
  or a
  jr nz,codeShow
  ld hl,CdRows
  ld b,a

.find:
  call ldDE
  push hl
  ld hl,(RegPC)
  call cpHD
  pop hl
  jr z,.pc
  inc b
  ld a,(CdCnt)
  cp b
  jr nz,.find
  call cdAtPc
  jr .again

.pc:
  ld a,(CdSel)
  cp b
  ld a,b
  ld (CdSel),a
  jr nz,.again

; Once Code is drawn, the first 64 bytes
; of its row buffer are free until the
; next lcdClear. Keep the program's
; eight glyphs there.

codeShow:
  call lcdFlags
  ret c
  ld d,$40
  call cgAddr
  in a,(LCDDAT)  ; Prime the LCD's data
                 ; register.
  ld d,0         ; Address of the
                 ; discarded read.
  ld b,64

.save:
  call cgWait
  ret c

.addr:
  in a,(LCDCMD)
  and 63
  cp d           ; AC may change just
                 ; after busy clears.
  jr nz,.read
  dec e
  jr nz,.addr
  ret

.read:
  ld d,a
  ld hl,LcdMem
  call addA
  in a,(LCDDAT)  ; One full turn, in
                 ; either entry
                 ; direction.
  ld (hl),a
  djnz .save
  ld hl,CgOwned
  inc (hl)
  ld d,$50       ; Install slots 2, 4
                 ; and 6.
  ld hl,CgRows

.glyph:
  ld bc,8*256+LCDDAT

.row:
  call cgAddr
  inc d
  outi
  jr nz,.row
  ld a,d
  add a,8
  ld d,a
  jp p,.glyph
  jr cgDone

cgFree:
  ld hl,CgOwned
  ld a,(hl)
  or a
  ret z
  dec (hl)
  ld hl,LcdMem
  ld d,$40
  ld bc,64*256+LCDDAT

cgWrite:
  call cgAddr
  inc d
  outi
  jr nz,cgWrite

cgDone:
  ld d,$80       ; Return to display
                 ; RAM.

; Select the address and wait for the
; controller to finish.

cgAddr:
  call cgWait
  ld a,d
  out (LCDCMD),a

cgWait:
  ld e,0

.wait:
  in a,(LCDCMD)
  rlca
  ret nc
  dec e
  jr nz,.wait
  ret

; Breakpoint, current PC, and their
; overlay.

CgRows:   DB    0,0,24,28,24,0,0,0
  DB 16,24,20,18,20,24,16,0
  DB 16,24,28,30,28,24,16,0

; Code's text field, columns 6 to 18, or
; 2 to 18 with the addresses hidden.
; Names and Find keep lcdAddr.

cdAddr:
  call lcdAddr
  ld a,(EditView)
  rra            ; Addresses shown?
  ret nc
  push hl
  inc hl
  inc hl
  ld (LcdOut),hl
  pop hl
  ret

; DE at the marker and HL the address:
; the address unless it is hidden, and
; DE at the gutter.

cdW:
  ld a,(EditView)
  rra
  jp nc,incW
  inc de
  ret
