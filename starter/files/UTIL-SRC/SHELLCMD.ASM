; SHELL.COM's SERVICES and TYPE, with
; the file and console helpers.
; Included by shell.asm, which enters
; each handler with HL after its word.

; SERVICES: each resident from the
; lowest owner upward: its header's name
; and its pages, up to the next owner or
; the BDOS stub's page. Each line starts
; with CR LF.

CMDSVC:
  ld a,(SH_SVC)  ; the lowest owner

SV1:
  or a
  jr z,SV3       ; the list's end
  ld h,a         ; its header page
  call CRLF      ; a new line, HL kept
  ld l,17        ; the header's name
  ld b,8
  call PUTTRIM   ; its name
  call putSp     ; then a space
  push hl        ; the owner's page
  ld l,8         ; the next owner's page
  ld a,(hl)      ; 0: the stub next
  or a
  jr nz,SV2      ; 0: the stub is next
  ld a,(SH_STUB+1)

SV2:
  sub h          ; the pages it owns
  ld l,a
  ld h,0
  ld e,h         ; EHL: the count
  call PUTNT     ; then the count
  pop hl         ; the owner's page
  ld l,8
  ld a,(hl)      ; the next owner
  jr SV1         ; the next owner

SV3:
  jp BDONE       ; code 0

; BDOS by the byte after the CALL: the
; function times two, with bit 0 the
; FCB, 0 FCBONE and 1 CFCB.

DOSSEQ:
  ex (sp),hl     ; HL: after CALL
  ld c,(hl)      ; the byte after CALL
  inc hl         ; past the byte
  ex (sp),hl     ; return past it
  srl c          ; C = the function
  ld de,FCBONE   ; bit 0 clear
  jr nc,DOSGO    ; bit 0 clear
  ld de,CFCB     ; bit 0 set

DOSGO:
  jp BDOS

; VIEW and TYPE: Enter advances to the
; next 16 KB. Esc closes the file.

cmdView:
  ld de,useView
  jr readText

CMDTYPE:
  ld de,UseType

readText:
  call args      ; name for errors
  or a
  jp z,OVBAD     ; missing name
  ld de,FCBONE
  call CPNAME    ; one complete name
  call ENDCHK
  call CRLF      ; after the line
  call SETDMA
  call DOSSEQ
  DB 15*2+0      ; open it
  inc a
  jp z,BADW      ; missing file

  call vLocal
  jr z,TY1
  ld hl,(6)
  ld de,STKTOP+$4011 ; 16 KB + notice
  or a
  sbc hl,de
  jr c,TY1
  ld de,STKTOP

.read:
  push de
  call SETDMA
  call DOSSEQ
  DB 20*2
  pop de
  or a
  jr nz,.show
  ld hl,DEFDMA

.copy:
  ld a,(hl)
  cp $1A
  jr z,.show
  push hl
  ld hl,STKTOP+$4000
  or a
  sbc hl,de
  pop hl
  jr nz,.save
  push hl        ; pending DMA byte
  ld hl,MoreTxt
  ld bc,MoreLen
  ldir
  call tyView
  pop hl
  jr c,TYEND
  ld de,STKTOP

.save:
  ld a,(hl)
  ld (de),a
  inc de
  inc l
  jr nz,.copy
  jr .read

.show:
  call tyView
  call tyClose
  jp sameRow

tyView:
  ld hl,STKTOP
  ld b,0
  ld c,TN_VIEW
  jp TEC_SVC

TY1:
  call DOSSEQ
  DB 20*2+0      ; the next record
  or a
  jr nz,TYEND    ; its end or an error
  ld hl,DEFDMA

TY2:
  ld a,(hl)
  cp $1A         ; the text's end
  jr z,TYEND
  ld e,a
  call PUTC
  inc l          ; 00h past the record
  jr nz,TY2
  jr TY1         ; the next record

TYEND:
  call tyClose
  jp BDONE

tyClose:
  call DOSSEQ
  DB 16*2+0      ; close it
  ret

MoreTxt:  DB    10,"[Enter for more]"
MoreEnd:
MoreLen   EQU   MoreEnd-MoreTxt
useView:  DB    "VIEW file$"
UseType:  DB    "TYPE file$"

; The operand: past spaces, with PIECE
; at it for a refusal. A is its first
; byte.

args:
  ld (Syntax),de ; usage if refused
  call SKIPSP
  ld (PIECE),hl  ; name for errors
  ret

; The operands' parsers. Each refuses
; through OVBAD with the usage, so the
; command starts a new row only after
; taking its operands.

; Past spaces, a name at HL into the
; FCB at DE, refused if bad. Returns HL
; at the delimiter and DE at the FCB.

PNAME:
  call SKIPSP
  push de        ; keep the FCB
  call PARSEFCB
  pop de
  ret nc         ; a good name

; Show the command's usage on a new row.

OVBAD:
  call CRLF      ; after the line
  ld de,(Syntax)
  jp ERRMSG

; Refuse text after the last name. DE
; is kept.

ENDCHK:
  call SKIPSP    ; past spaces
  or a
  ret z          ; the tail's end
  jr OVBAD       ; refused

; A complete name at HL into the FCB
; at DE, as CPPARSE. CPCHK checks the
; FCB parsed last. HL is kept.

CPNAME:
  call CPPARSE   ; parse, then check

CPCHK:
  call UNAMBIG   ; empty or wild?
  jr c,OVBAD     ; empty or wild
  ret

; A name as PNAME parses it, a zero
; drive made the current one.

CPPARSE:
  call PNAME

useDrive:
  ld a,(de)      ; its drive byte
  or a
  ret nz         ; a drive was named
  ld a,(CURDSK)
  and $0F        ; the current drive
  inc a          ; the current drive
  ld (de),a
  ret

; The parser, the FCB check and the
; name printer.

; The ROM's name parser, TN_PARSE: the
; name at HL into the 36-byte FCB at
; DE, whose drive, name, type and rest
; are cleared first. Carry for a bad
; name or drive. Returns HL at the
; delimiter. FCBBASE keeps the FCB for
; UNAMBIG. Changes AF, BC and DE.

; Reject a drive beyond C before a
; disk call can cause a select error.

checkDrv:
  ld a,(hl)
  sub 'A'
  cp 3
  ret c
  cp 26
  ret nc
  inc hl
  ld a,(hl)
  dec hl
  cp ':'
  ret nz
  ld a,(hl)
  sub 'A'

noDrive:
  push af
  call CRLF
  ld de,NoDriveM
  call PUTS
  pop af
  call putDrv
  jp FAILED

NoDriveM: DB    "No such drive $"

PARSEFCB:
  call checkDrv
  ld (FCBBASE),de
  ld c,TN_PARSE
  jp TEC_SVC     ; the ROM's parser

; Carry if the FCB at FCBBASE has no
; name, or a ? in its name or type.
; HL and BC are kept.

UNAMBIG:
  push hl
  push bc
  ld hl,(FCBBASE)
  inc hl
  ld a,(hl)      ; the name's first
  cp SPACE       ; blank: no name
  jr z,UNA1      ; no name: Z, carry
  ld bc,11       ; name and type
  ld a,'?'       ; wild?
  cpir           ; Z if a ? is found

UNA1:
  pop bc         ; restore
  pop hl
  scf            ; Z: carry, refused
  ret z          ; refused
  or a           ; NZ: clear carry
  ret

; B bytes at HL, each masked to seven
; bits: a name, its spaces left out.

PUTTRIM:
  ld c,SPACE     ; spaces left out

PT0:
  ld a,(hl)      ; the next byte
  and $7F
  cp c           ; left out?
  jr z,PTSK      ; a space: none
  call putA      ; print it

PTSK:
  inc hl         ; on through the name
  djnz PT0
  ret
