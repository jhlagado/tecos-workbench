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
  call cdRaw     ; compare raw labels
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
  call cleanLbl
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

; Fetch the volume on DDRV. A is its
; drive. Carry if none is mounted.

viewVol:
  ld e,0

.find:
  call cdRead
  ret c
  ld a,(CdOnDr)
  ld hl,DDRV
  inc e
  cp (hl)
  jr nz,.find
  ret

; Fetch descriptor E, preserving DE.

cdRead:
  call cdRaw
  ret c

; Keep delimiters and attributes out
; of every displayed descriptor.

cleanLbl:
  ld hl,CdLabel
  ld b,11

.byte:
  ld a,(hl)
  sub SPACE
  cp 95
  jr c,.next
  ld (hl),'?'

.next:
  inc hl
  djnz .byte
  or a
  ret

cdRaw:
  push de
  ld hl,CdDesc
  ld c,TN_DESC
  call TEC_SVC
  pop de
  ret

; Fn+5/6 use the marked rows in
; display order. With no marks, mark
; the current file until the picker
; returns. Only file rows have bit 7.

dirBatch:
  sub '4'
  ld (Action),a
  push hl
  call findMark
  pop de
  jr nz,.pick    ; HL at first mark
  ex de,hl
  bit 7,(hl)
  jp z,dirView   ; totals
  ld de,12
  add hl,de

.pick:
  ld b,(hl)
  push bc
  push hl
  ld (hl),'*'
  ld hl,0
  ld (DNEXT),hl  ; validate before mount
  call gather
  call destList
  pop hl
  pop bc
  jr nc,.send
  ld (hl),b      ; restore old mark
  jp dirView

.send:
  ld (Target),a
  xor a
  ld (ByName),a
  ld (All),a
  ld hl,DDRV
  inc (hl)       ; shellops counts A=1

; Reuse consumed text for the batch.
; A 16-byte node fits before the next
; row. No writes to disk until every
; selected name has passed validation.

  ld hl,STKTOP
  ld (Here),hl
  ld (DNEXT),hl
  call gather
  call CRLF
  ld e,$FF
  call errMode
  ld hl,CFCB
  ld de,DHEAD    ; picker map now free
  ld bc,36
  ldir
  call fileNext
  ld e,0
  call errMode
  ld hl,DHEAD
  ld de,CFCB
  ld bc,36
  ldir
  ld a,(CFCB)
  dec a
  jp openDir

findMark:
  ld bc,(DNUM)
  ld hl,Rows+12

.find:
  ld a,b
  or c
  ret z
  ld a,(hl)
  cp '*'
  jr z,.found
  call nextMark
  jr .find

.found:
  or a
  ret

gather:
  ld de,RowMap
  ld bc,(DNUM)
  ld hl,Rows+12

.row:
  ld a,(hl)
  call nextMark
  push bc
  push hl
  ex de,hl
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  push hl
  cp '*'
  jr nz,.skip
  ex de,hl
  push hl
  call chkNode
  pop hl
  ld de,(DNEXT)
  ld a,d
  or e
  jr z,.skip
  ld bc,16
  ldir
  ld (DNEXT),de

.skip:
  pop de
  pop hl
  pop bc
  ld a,b
  or c
  jr nz,.row
  ret

; Validate and copy a masked node.
; Suppress the dot for an empty type.

chkNode:
  ld de,pickName+2
  push hl
  ld b,8
  call chkField
  jp z,badPick   ; empty stem
  pop hl
  ld bc,8
  add hl,bc
  ld a,'.'
  ld (de),a
  inc de
  ld (pickType),de
  ld b,3
  call chkField
  jr nz,.end
  dec de
  ld (pickType),de

.end:
  xor a
  ld (de),a
  ret

; TN_PARSE exclusions, delimiters,
; wildcards and shell separators.

badSet:   DB    "<>,;:[]%|()/",92
          DB    ".=?*!&",$7F
badEnd:

; Only trailing padding is legal.
; Z on return means an empty field.

chkField:
  push de
  call DRTRIM
  pop de
  ld a,b
  or a
  ret z

.check:
  ld a,(hl)
  cp SPACE+1
  jp c,badPick
  push hl
  push bc
  ld hl,badSet
  ld bc,badEnd-badSet
  cpir
  pop bc
  pop hl
  jp z,badPick
  cp 'a'
  jr c,.valid
  cp 'z'+1
  jp c,badPick

.valid:
  ld (de),a
  inc de
  inc hl
  djnz .check
  or a
  ret

; HL at mark, BC rows left. Keep A.

nextMark:
  push af

.byte:
  ld a,(hl)
  inc hl
  cp LF
  jr nz,.byte
  push de
  ld de,12
  add hl,de
  pop de
  pop af
  dec bc
  ret

; Enter on the volume row. A change
; of directory would discard marks.

browse:
  cp '2'
  jp nc,dirView
  ld (Action),a
  call findMark
  jr z,.list
  ld hl,Unmark
  ld de,UnmarkE
  call pickView
  jp dirView

.list:
  ld a,(Action)
  cp 9
  jr z,.cycle
  xor a
  ld (Action),a
  call destList
  jp c,dirView
  dec a
  jr .open

; Tab uses the viewed drive, never
; the prompt. Check both neighbours
; in order without mounting either.

.cycle:
  ld a,(DDRV)

.next:
  inc a
  cp 3
  jr c,.drive
  xor a

.drive:
  ld hl,DDRV
  cp (hl)
  jp z,dirView
  ld b,a
  ld e,0

.scan:
  push bc
  call cdRaw
  pop bc
  ld a,b
  jr c,.next
  ld hl,CdOnDr
  inc e
  cp (hl)
  jr nz,.scan

.open:
  ld hl,CFCB+1
  ld b,11

.all:
  ld (hl),'?'
  inc hl
  djnz .all

openDir:
  ld hl,Rows
  ld (dirEnd),hl
  jp DR3

Unmark:   DB    "Unmark files first"
UnmarkE:

; The volume map reuses hash heads
; only after DIR has resolved every
; file. The volume text follows the
; summary. Each row has 14 bytes.
; The drive map reuses DHEAD while
; its text occupies the upper half.

destList:
  ld de,(dirEnd)
  ld (VolStart),de
  ld hl,DHEAD
  ld (VolMap),hl
  ld a,(DDRV)
  cp 2
  jr z,.fromC
  xor 1
  jr .first

.fromC:
  ld a,(CURDSK)
  and 1

.first:
  call destRow
  xor 1
  call destRow
  ld a,2
  call destRow
  ld a,(SH_SYS)
  dec a
  ld hl,DDRV
  cp (hl)
  jr z,.free
  push af
  ld hl,(VolStart)
  or a
  sbc hl,de
  jr nz,.system
  call putBack

.system:
  pop af
  call destAdd

.free:
  xor a

.next:
  push de
  ld e,a
  call cdRead
  ld a,e
  pop de
  jr c,.show
  push af
  ld hl,CdOnDr
  bit 7,(hl)
  jr z,.skip
  call saveIdx
  ld a,'-'
  call volLine

.skip:
  pop af
  inc a
  cp 127
  jr c,.next

.show:
  ld hl,(VolStart)
  call pickView
  call mapRow
  ret c
  ld e,a
  ld (CdIdx),a
  call cdRead
  ret c
  ld a,(CdOnDr)
  inc a
  jr z,.mount
  cp 4           ; mounted A to C
  ccf
  ret

; Browsing mounts on the viewed drive.
; For a transfer choose the drive, with
; Back as the default. Never change C,
; SYSTEM or a transfer's source drive.

.mount:
  ld a,(Action)
  or a
  ld a,(DDRV)
  jr z,.view
  ld hl,DHEAD
  ld (VolMap),hl
  ld de,DriveTxt
  call putBack
  xor a
  call offerDrv
  ld a,1
  call offerDrv
  ld hl,DriveTxt+6
  or a
  sbc hl,de
  jr z,.failedNo
  ld hl,DriveTxt
  call pickView
  call mapRow
  ret c
  call canMount
  jr .check

.view:
  call notSys

.check:
  jr z,.fixed
  ld a,b
  cp 2
  jr nc,.fixed
  push af
  ld a,(CdIdx)
  ld e,a
  ld c,TN_MOUNT
  call TEC_SVC
  jr c,.failed
  pop af
  inc a
  or a
  ret

.failed:
  pop af

.failedNo:
  ld hl,MountErr
  ld de,MountEnd
  jr .say

.fixed:
  ld hl,FixedErr
  ld de,FixedEnd

.say:
  call pickView
  scf
  ret

GoBack:   DB    " Back",LF
MountErr: DB    "Cannot mount volume"
MountEnd:
FixedErr: DB    "This drive is fixed"
FixedEnd:

pickView:
  ld b,1
  ld c,TN_VIEW
  jp TEC_SVC

offerDrv:
  call canMount
  ret z
  ld a,b
  call saveIdx
  add a,'A'
  ld (de),a
  inc de
  ld hl,MountTxt
  ld bc,8
  ldir
  jp volLabel

; Z refuses drive A: the source of a
; transfer or SYSTEM. B is the drive.

canMount:
  ld hl,DDRV
  cp (hl)
  ret z

notSys:
  ld b,a
  ld a,(SH_SYS)
  dec a
  cp b
  ret

MountTxt: DB    ": mount "

destRow:
  ld hl,DDRV
  cp (hl)
  ret z
  ld hl,SH_SYS
  inc a
  cp (hl)
  jr nz,.add
  dec a
  ret

.add:
  dec a

destAdd:
  push af
  push de
  ld e,0
  ld b,a

.find:
  push bc
  call cdRead
  pop bc
  jr c,.none
  ld a,(CdOnDr)
  inc e
  cp b
  jr nz,.find
  ld a,e
  dec a
  call saveIdx
  pop de
  ld a,b
  add a,'A'
  call volLine
  pop af
  ret

.none:
  pop de
  pop af
  ret

; After pickView, put the saved index
; of row BC in A. Carry rejects Esc,
; Back and rows past the map. Called
; flat to spare the picker's stack.

mapRow:
  ret c
  ld hl,DHEAD
  add hl,bc
  ret c          ; wrapped address
  ld de,(VolMap)
  sbc hl,de      ; carry was clear
  add hl,de      ; same carry
  ccf
  ret c
  ld a,(hl)
  cp $FF
  ccf
  ret

; Append the Back row at DE.

putBack:
  ld hl,GoBack
  ld bc,6
  ldir
  ld a,$FF

saveIdx:
  ld hl,(VolMap)
  ld (hl),a
  inc hl
  ld (VolMap),hl
  ret

volLine:
  ld hl,RowMap-14
  or a
  sbc hl,de
  jp c,badPick

; Write drive letter A, a colon, the
; label and LF at DE.

volPut:
  ld (de),a
  inc de
  ld a,':'
  ld (de),a
  inc de

volLabel:
  ld hl,CdLabel
  ld bc,11
  ldir
  ld a,LF
  ld (de),a
  inc de
  ret
