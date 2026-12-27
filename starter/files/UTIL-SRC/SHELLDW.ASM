; SHELL.COM's DIR /W, the names alone.
; Included by shell.asm.

; /W selects the compact listing, its
; pattern after the W. Another switch
; is refused, as the parser refuses a
; slash. Any other text is DIR's
; pattern.

dirMode:
  ld de,UseDir
  call args
  cp '/'         ; a switch?
  jp nz,CMDDIR   ; no: the full listing
  inc hl
  ld a,(hl)      ; switch letter
  cp 'W'         ; upper case tail
  jp nz,OVBAD    ; show usage
  inc hl         ; the pattern after /W

; DIR /W uses the search DMA record
; directly. Ask TN_INFO for the width
; and TN_PAGE to pause at row breaks.

  call DIRPAT    ; the pattern
  call SETDMA
  xor a
  ld (DIRCOL),a
  ld c,TN_INFO
  call TEC_SVC
  ld a,l
  or a
  jr nz,DIRW80
  ld a,80        ; serial width 80

DIRW80:
  ld (DIRNCOL),a    ; the width
  call DOSSEQ    ; first public match
  DB 17*2+1      ; 17: CFCB

DIRLOOP:
  inc a
  jr z,DIRDONE
  call DRENT     ; HL: the entry
  jr c,DIRNEXT   ; SYS: hidden
  push hl        ; entry until DIRNAME

; C: the entry's width, as DIRNAME
; prints it: its bytes but spaces, and
; with a type a dot.

  ld bc,11*256   ; 11 bytes, none yet

DIRLEN:
  inc hl         ; the user's passed
  ld a,(hl)
  and $7F
  cp SPACE
  jr z,DIRLEN1   ; a space: none
  inc c
  ld a,b
  cp 3           ; the type's first?
  jr nz,DIRLEN1
  inc c          ; its dot

DIRLEN1:
  djnz DIRLEN
  ld a,(DIRNCOL)
  ld d,a         ; the width

; DIRCOL is the row's columns so far, 0
; before the first. The entry goes on
; the row with a space before it if it
; fits, else on a new row: the first
; visible row needs no leading newline,
; later rows use LSTNL. Carry enters
; BDONE with the saved entry pointer
; discarded on return to the ROM.

DIRHEAD:
  ld hl,DIRCOL
  ld a,(hl)      ; the row's so far
  ld (hl),c      ; a new row's
  or a
  jr z,DIRNAME   ; first row: no newline
  add a,c
  cp d           ; with a space, fits?
  jr c,DIRSEP    ; on this row
  call LSTNL     ; listing row break
  jp c,BDONE     ; abort abandons word
  jr DIRNAME

DIRSEP:
  inc a          ; and the space
  ld (hl),a
  ld e,SPACE     ; inter-entry separator
  call PUTC

; Print the saved entry: eight name
; bytes through PUTTRIM, then, unless
; the type's first byte is SPACE, a dot
; and three type bytes. Attribute bits
; and all spaces are omitted.

DIRNAME:
  pop hl         ; recover entry base
  inc hl         ; skip user byte
  ld b,8         ; positive name length
  call PUTTRIM   ; all spaces omitted
  ld a,(hl)      ; first type byte
  and $7F        ; ignore attribute bit
  cp SPACE
  jr z,DIRNEXT   ; SPACE: omit all type
  ld e,'.'
  call PUTC
  ld b,3         ; positive type length
  call PUTTRIM   ; print masked type

; Continue through BDOS 18 and enter
; DIRLOOP with A's result.

DIRNEXT:
  call DOSSEQ    ; public continuation
  DB 18*2+1      ; 18: CFCB
  jr DIRLOOP

; Finish DIR: BDONE ends the last
; row; none listed is NO FILE.

DIRDONE:
  ld a,(DIRCOL)
  or a
  jp nz,BDONE
  ld de,NoMatch
  jp ERRMSG

UseDir:   DB    "DIR [/W] [pattern]$"
