; SHELL.COM's CD: the volume on a drive.
; Included by shell.asm.

; CD selects locally, lists elsewhere.
; Both show volumes with sizes. CD
; d: shows one. CD [d:]NAME puts a
; volume on a drive. A refused one keeps
; the old volume.

cd:
  ld de,UseCd
  call args      ; first operand
  ld b,a         ; keep first byte
  ld a,(CURDSK)
  and $0F        ; drive bits only
  ld (CdDrv),a   ; the current drive
  ld a,b
  or a
  jp z,cdAll     ; list the card
  cp '?'
  jp z,OVBAD     ; reject old syntax
  inc hl
  ld a,(hl)      ; a drive's colon?
  dec hl
  cp ':'
  jr nz,.name    ; no drive prefix
  ld a,(hl)
  sub 'A'        ; zero-based drive
  cp 3
  jp nc,noDrive  ; past C:
  ld (CdDrv),a   ; requested drive
  inc hl
  inc hl         ; past colon
  push hl
  call SKIPSP    ; only spaces left?
  pop hl         ; restore name start
  or a
  jr z,cdAlone   ; CD d:

; While a script runs, a volume on its
; drive is refused: its next record
; would be read from another.

.name:
  ld a,(SH_SOPEN)
  or a
  jr z,.free     ; no script open
  ld a,(CdDrv)
  inc a          ; one-based drive
  ld b,a
  ld a,(SH_SFCB)    ; script drive
  cp b
  jp z,cdBusy    ; still in use

; The name, up to eleven bytes, padded
; with spaces into CdName. A longer one
; is refused, as is text after it.

.free:
  ld de,CdName
  ld b,12        ; the room left, + 1

.byte:
  ld a,(hl)      ; next name byte
  cp SPACE+1
  jr c,.pad      ; end of name
  dec b
  jp z,OVBAD     ; too long
  ld (de),a      ; copy to key
  inc de
  inc hl
  jr .byte       ; scan on

.pad:
  dec b
  jr z,.find     ; exact width
  ld a,SPACE

.blank:
  ld (de),a      ; pad the key
  inc de
  djnz .blank    ; fill to eleven

.find:
  call ENDCHK    ; refuse extra words
  call CRLF
  call volFind   ; scan descriptors
  ld a,(CdIdx)
  or a
  jp z,cdNone    ; no such volume

cdCheck:
  ld a,(CdOn)    ; assigned drive
  ld hl,CdDrv
  cp (hl)
  jr z,cdShow    ; already there
  inc a          ; FFh: on no drive
  jp nz,cdElse   ; mounted elsewhere
  ld a,(hl)
  cp 2           ; drive C?
  jr nz,.mount   ; A: or B:
  ld a,(SH_SYS)
  cp 3           ; SYSTEM on C:?
  ld de,FixMsg
  jp z,ERRMSG    ; SYSTEM stays on C:

.mount:
  ld a,(CdIdx)
  dec a          ; descriptor index
  ld e,a
  ld b,(hl)      ; target drive
  ld c,TN_MOUNT
  call TEC_SVC   ; flushes, then mounts
  ld de,CdMsg
  jp c,ERRMSG    ; old mount remains

; The prompt shows the current drive's
; volume. Another drive's is shown here.

cdShow:
  ld a,(CURDSK)
  and $0F        ; current drive
  ld hl,CdDrv
  cp (hl)
  jp z,sameRow   ; prompt shows it
  jr cdPrint

; The volume on d: and its size.

cdAlone:
  call CRLF
  ld a,(CdDrv)
  ld e,a
  call PDRIVE    ; d:NAME
  ld a,2         ; that drive's size
  call volWalk
  jp BDONE

cdPrint:
  ld a,(CdDrv)   ; requested drive
  ld e,a
  call PDRIVE    ; d:NAME
  jp BDONE

; A single command at a local prompt.
; The last part of a chain has no next
; part, so check its start as well.

cdAll:
  call vLocal
  jr z,cdPrints
  jp cdPick

vLocal:
  ld a,(Mode)
  ld hl,SH_SOPEN
  or (hl)
  ld hl,SH_NEXT+1
  or (hl)
  jr nz,.no
  ld hl,SH_STATE
  bit SHB_CHN,(hl)
  jr nz,.no
  call skipLead
  ld a,(SH_RUN)  ; same page
  cp l
  jr nz,.no
  ld a,(ABIMIN)
  cp 15
  jr c,.no
  call svcInfo
  ld a,b
  and HWBVDC+HWBCLM
  cp HWBVDC+HWBCLM
  jr z,.no
  ld a,h         ; display height
  or a
  ret

.no:
  xor a
  ret

cdPrints:
  call CRLF
  ld a,1         ; list all volumes
  call volWalk
  jp BDONE       ; end of card

cdNone:
  call cdSay     ; unknown volume
  ld a,(CdName+10)
  cp SPACE+1     ; 11 chars? next row
  jp badMiss

cdBusy:
  call CRLF
  ld de,BusyMsg
  jp ERRMSG

cdSay:
  ld hl,CdName
  ld b,11        ; label width
  jp PUTTRIM

; The volume is on another drive.

cdElse:
  call cdSay     ; volume name
  ld de,OnMsg
  call PUTS
  ld a,(CdOn)    ; actual assignment
  call putDrv
  call CRLF
  jp FAILED      ; command refused

OnMsg:    DB    " is on $"
FixMsg:   DB    "C: SYSTEM is fixed$"
CdMsg:    DB    "Cannot mount volume$"
UseCd:    DB    "CD [d:][volume]$"
BusyMsg:  DB    "Script drive in use$"

; Describe the card's volumes in turn
; until one is refused. CdName's sets
; CdIdx to its number plus one and CdOn
; to its drive, FFh for none. volWalk
; with A 1 lists each one too, and with
; A 2 prints the size of CdDrv's.
; Changes all.

volFind:
  xor a          ; lookup only

volWalk:
  ld (CdList),a  ; remember mode
  xor a
  ld (CdIdx),a   ; no match yet
  ld e,a         ; from the first

.next:
  call cdRead    ; keeps index
  ret c          ; past the last
  ld hl,CdLabel  ; compare labels
  push de
  ld de,CdName
  ld b,11        ; fixed width

.same:
  ld a,(de)
  cp (hl)
  jr nz,.list    ; different name
  inc hl
  inc de
  djnz .same     ; compare all bytes
  pop de
  push de
  call cdMatch

.list:
  ld a,(CdList)
  dec a
  call z,volRow  ; A is 0 after PUTS
  dec a
  call z,volOn   ; size if requested
  pop de
  inc e          ; next descriptor
  jr .next

; The size of the volume in CdDesc, if
; it is on CdDrv.

volOn:
  ld a,(CdOnDr)
  ld hl,CdDrv
  cp (hl)
  ret nz         ; on another drive
  jr volSize

; A row for the volume in CdDesc: its
; label, padded, its drive and its size,
; twenty columns at most.

volRow:
  call CRLF
  ld hl,CdLabel
  ld b,11
  ld c,0         ; keep the spaces
  call PT0       ; padded label
  ld a,(CdOnDr)
  cp 3
  jr nc,volSize  ; on no drive
  call putSp     ; one blank
  ld a,(CdOnDr)
  call putDrv

; The size in CdDesc, in whole MiB.

volSize:
  call cdSize
  ld de,SizeMsg
  jp PUTS

cdSize:
  ld a,(CdDesc+9)   ; blocks / 256
  rrca
  rrca
  rrca           ; 2048 per MiB
  add a,'0'
  ld (SizeMsg+1),a  ; one digit
  ret

SizeMsg:  DB    " 0 MB$"

; Drive A as its letter and a colon.

putDrv:
  add a,'A'      ; drive letter
  call putA
  ld e,':'       ; drive suffix
  jp PUTC

; One row per descriptor.

cdPick:
  ld de,DBASE
  xor a

.load:
  push de        ; next row
  ld e,a
  call cdRead
  ld a,e
  pop de
  jr c,.loaded
  push af
  ld a,SPACE
  ld hl,CdLabel
  ld bc,11
  ldir
  ld (de),a      ; gap before drive
  inc de
  ld a,(CdOnDr)
  inc a          ; FFh means unmounted
  ld hl,$2020    ; two spaces
  jr z,.drive
  add a,'A'-1
  ld l,a
  ld h,':'

.drive:
  ld a,l
  ld (de),a
  inc de
  ld a,h
  ld (de),a
  inc de
  call cdSize
  ld hl,SizeMsg
  ld bc,5
  ldir
  ld a,10
  ld (de),a
  inc de
  pop af
  inc a
  cp 127
  jr c,.load

.loaded:
  ld hl,DBASE
  ld b,1
  ld c,TN_VIEW
  call TEC_SVC
  jp c,sameRow
  ld e,c
  call cdRead
  jp c,BDONE
  call cdMatch
  ld hl,CdLabel
  ld de,CdName
  ld bc,11
  ldir           ; for cdElse
  jp cdCheck

; Remember the index and assignment.

cdMatch:
  ld a,e         ; matching index
  inc a
  ld (CdIdx),a   ; one-based index
  ld a,(CdOnDr)
  ld (CdOn),a    ; drive or FFh
  ret

; Fetch descriptor E, preserving DE.

cdRead:
  push de
  ld hl,CdDesc
  ld c,TN_DESC
  call TEC_SVC
  pop de
  ret
