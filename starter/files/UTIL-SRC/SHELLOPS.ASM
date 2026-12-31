; COPY, MOVE and DEL. Snapshot names
; and sizes in DIR's table first. No
; open search survives a file change.
; Reuse CD's fields and the spare end
; of the table header for the target.

; Action 0 deletes, 1 copies, 2 moves.

cmdDel:
  xor a          ; delete
  jr fileCmd

CMDCOPY:
  ld a,1         ; copy
  jr fileCmd

cmdMove:
  ld a,2         ; move or rename

fileCmd:
  ld (Action),a  ; keep across calls
  ld de,CFCB     ; source pattern
  call fileArg   ; require a word
  ld a,(CFCB+1)
  cp SPACE       ; drive only?
  jp z,usage     ; require a name
  ld a,(Action)
  or a
  jr z,.end      ; DEL ends here
  ld a,(hl)
  cp SPACE       ; separate operands
  jp nz,usage
  ld de,Target   ; destination FCB
  call fileArg
  ld a,(Target+1)   ; first stem byte
  cp SPACE       ; drive alone?
  jr nz,.named
  dec hl
  ld a,(hl)
  inc hl
  cp ':'         ; drive alone
  jr nz,usage
  ld a,(Target+9)
  cp SPACE       ; reject lone type
  jr nz,usage
  xor a          ; take each name
  jr .save

.named:
  call UNAMBIG   ; no wild target
  jr c,usage
  ld de,CFCB     ; source again
  ld (FCBBASE),de
  call UNAMBIG   ; one source only
  jr c,usage
  ld a,1         ; fixed destination

.save:
  ld (ByName),a  ; set once per batch
  xor a
  ld (All),a     ; ask at each conflict

.end:
  call SKIPSP    ; trailing blanks
  or a
  jr nz,usage    ; no third operand
  call errOn
  ld a,(CFCB)    ; source drive
  ld (DDRV),a    ; keep through MAKE
  call countDir  ; unique names
  jr z,emptyLst
  ld hl,DNODE
  ld (Here),hl   ; first match
  ld a,(Action)
  or a
  jp nz,transfer
  ld hl,CFCB
  call notRun    ; before asking
  jp askDel      ; confirm once

; Search for the pattern in CFCB. HL and
; DNUM are the number of names, with Z
; for none.

countDir:
  call scanDir   ; all extents
  ld hl,(DNEXT)  ; end of table
  ld de,DNODE
  sbc hl,de      ; bytes in use
  ld b,4         ; sixteen per node

.halve:
  srl h          ; halve the span
  rr l
  djnz .halve    ; divide by 16
  ld (DNUM),hl

; HL is the number shown, Z if none.

anyFile:
  ld hl,(DNUM)
  ld a,h
  or l
  ret

; Parse one required name into DE.

fileArg:
  call SKIPSP    ; start of word
  or a
  jr z,usage     ; missing operand
  push de        ; keep FCB address
  call PARSEFCB  ; fill all 36 bytes
  pop de
  jr c,usage     ; malformed name
  jp useDrive    ; resolve default

usage:
  call CRLF      ; after command
  ld a,(Action)
  ld de,UseDel   ; DEL takes one word
  or a
  jr z,.show
  ld de,UseCopy
  dec a          ; COPY is action 1
  jr z,.show
  ld de,UseMove  ; MOVE takes two

.show:
  jp ERRMSG      ; show syntax

; Only a missing DEL target is harmless
; during a script.

emptyLst:
  ld de,NoMatch
  ld a,(Action)
  or a
  jp nz,fileFail    ; COPY or MOVE
  call scrOpen
  jp z,fileFail  ; typed DEL
  call PUTS      ; nothing to clean
  jp fileEnd

; Load the name and size at the cursor.

loadName:
  ld a,(DDRV)    ; source drive
  ld (FCBONE),a
  ld hl,(Here)   ; table cursor
  ld de,FCBONE+1
  ld bc,11       ; stem and type
  ldir           ; masked key
  ld de,FCBONE+33
  ld c,3         ; three bytes
  ldir           ; maximum record
  xor a
  ld (FCBONE+12),a  ; first extent
  ld (FCBONE+14),a  ; first module
  ld (FCBONE+32),a  ; first record
  ld hl,FCBONE
  ld (FCBBASE),hl   ; for UNAMBIG
  ret

; One decision and one BDOS call for the
; whole deletion. The pattern also takes
; a name with a raw question mark.

askDel:
  call oneFile
  jr nz,.many    ; count and drive
  call loadName  ; single match
  call showName  ; include drive
  jr .ask

.many:
  ld hl,(DNUM)
  ld de,FilesOn  ; plural only
  call putCount
  ld a,(CFCB)    ; pattern drive
  dec a          ; zero-based
  call putDrv

.ask:
  ld de,DelAsk
  call ask       ; Enter or Esc
  ld hl,(DNUM)
  push hl        ; how many to delete
  call DOSSEQ    ; every match
  DB 19*2+1
  inc a
  pop hl         ; all of them
  jr z,.failed

.report:
  ld de,Deleted
  call putCount
  jp fileEnd     ; restore error mode

; Count again to see what a failure
; left.

.failed:
  push hl
  ld de,DelFail
  call PUTS
  call countDir
  ex de,hl       ; how many remain
  pop hl
  push de
  or a
  sbc hl,de      ; how many went
  ld de,Deleted
  call putCount
  call CRLF
  pop hl         ; how many remain
  ld de,Remain
  call putCount
  jp failEnd

; HL in decimal, then the text at DE.

putCount:
  push de
  ld e,0         ; zero high byte
  call PUTNT
  pop de
  jp PUTS

; Refuse a name or pattern at HL that
; matches the running script. Its next
; record could come from another file.

notRun:
  call scrOpen
  ret z          ; no script
  ld de,SH_SFCB
  ld b,12        ; drive and name

.byte:
  ld a,(hl)
  cp '?'
  jr z,.next     ; any byte matches
  ld a,(de)
  xor (hl)
  and $7F        ; attributes aside
  ret nz         ; another file

.next:
  inc hl
  inc de
  djnz .byte
  ld hl,SH_SFCB  ; name the script
  ld de,Running
  jp nameFail

; Print drive, stem and optional type.

showName:
  ld a,(hl)      ; one-based drive
  dec a
  call putDrv    ; letter and colon
  inc hl
  ld b,8         ; stem width
  call PUTTRIM
  ld a,(hl)      ; first type byte
  and $7F        ; mask attributes
  cp SPACE
  ret z          ; no extension
  call putDot    ; dot before type
  ld b,3
  jp PUTTRIM     ; omit padding

; Discard pending input, show choices
; and read the console, even in scripts.
; Matrix consoles take a fresh Enter.
; Serial consoles take Y then Enter,
; discarding input through each cue
; and waiting for a quiet interval.
; Returns NC to proceed, C to skip, or
; jumps to cancel on bare Esc.

ask:
  ld (AskMsg),de    ; keep choice text
  call svcInfo
  ld a,l         ; width, 0 on serial
  or a
  ld a,0         ; 0: matrix console
  jr nz,.show
  inc a          ; 1: serial, unarmed

.show:
  ld (AskSt),a   ; set console state
  call drain     ; drop prior input
  ld a,(AskSt)
  ld de,(AskMsg)    ; choice text
  or a           ; matrix console?
  jr z,.plain
  push de        ; keep choice text
  ld de,SerAsk   ; serial Y prefix
  call putRaw
  pop de
  inc de         ; skip CR,LF in text
  inc de
  call choices   ; show choices and Esc
  ld de,NlTxt
  call putRaw    ; end prompt line
  call drain     ; drop whole prompt
  jr .cue        ; show unarmed >

.plain:
  call choices   ; show matrix choices

.key:
  call poll      ; no echo
  or a
  jr z,.key      ; wait for a key
  cp 27
  jr z,.esc
  cp CR
  jr z,.cr
  and $DF        ; fold ASCII case
  ld b,a
  ld a,(Action)
  or a           ; DEL has no N or A
  jr z,.delKey
  ld a,b
  cp 'A'
  jr z,.all      ; replace the rest
  cp 'N'
  jr nz,.delKey

.skip:
  call CRLF
  scf            ; skip just this file
  ret

.delKey:
  ld a,(AskSt)
  or a           ; matrix ignores rest
  jr z,.key
  ld c,a         ; state: 1 or 2
  ld a,b
  cp 'Y'
  jr nz,.disarm  ; other key disarms
  dec c          ; already armed?
  jr nz,.key
  call drain     ; drop queued bytes
  jr nz,.reset   ; premature: disarm
  ld de,ArmTxt   ; Y + Enter confirms
  call putRaw
  call drain     ; drop ack-time input
  jr nz,.reset   ; premature: disarm
  ld a,2         ; armed if cue is quiet
  ld (AskSt),a

.cue:
  call cue       ; accept only Esc or N
  jr z,.key      ; quiet, take answers
  cp 27
  jp z,cancel    ; isolated Esc
  and $DF
  cp 'N'
  jr nz,.disarm
  ld a,(Action)
  or a           ; DEL cannot skip
  jr nz,.skip
  jr .disarm

.cr:
  ld a,(AskSt)
  dec a          ; 1: serial unarmed
  jr z,.key      ; ignore unarmed CR
  jr .yes        ; 0 matrix, 2 armed

.disarm:
  ld a,(AskSt)
  cp 2           ; was serial armed?
  jr nz,.key     ; stay 0 or 1

.reset:
  ld a,1         ; back to unarmed
  jp .show

; Esc alone cancels. An arrow or
; function key sends more bytes at once.
; Discard them all and ask again.

.esc:
  call soon
  jp z,cancel    ; Esc stops batch

.rest:
  call soon
  jr nz,.rest
  jr .disarm     ; sequence disarms Y

.all:
  call canAll
  jr z,.disarm   ; serial single file
  ld (All),a     ; the rest of the batch

.yes:
  call CRLF      ; answer complete
  or a           ; NC confirms
  ret

; Print the choices at DE. For COPY
; and MOVE add A where available.

choices:
  call putRaw
  ld a,(Action)
  or a           ; DEL has no A
  jr z,.esc
  call canAll
  jr z,.esc
  ld de,AllTxt
  call putRaw

.esc:
  ld de,EscTxt
  jr putRaw

; NZ for matrix or a serial batch.

canAll:
  ld a,(AskSt)
  or a
  jr nz,oneFile
  inc a          ; matrix keeps A
  ret


; Z for a single file.

oneFile:
  ld hl,(DNUM)
  dec hl
  ld a,h
  or l
  ret

; Send dollar-ended text at DE via
; direct output, without CHKKEY polling.

putRaw:
  ld a,(de)
  cp '$'         ; end of string?
  ret z
  push de
  ld e,a
  call conOut    ; raw console byte
  pop de
  inc de
  jr putRaw

; Show > and require quiet even if TX
; hid an escape prefix. Return a lone
; byte, 1 for a burst or 0 for quiet.

cue:
  ld e,'>'
  call conOut
  ld b,0         ; no input seen
  jr drTail

; Discard ready input. Allow time for
; escape tails. NZ if a byte was read.

drain:
  ld b,0         ; no input seen

drMore:
  push bc
  call poll
  pop bc
  or a
  jr z,drEnd     ; input is quiet
  ld b,1         ; saw at least one
  cp 27          ; escape prefix?
  jr nz,drMore

drTail:
  push bc
  call soon      ; wait for quiet
  pop bc
  jr z,drMore
  ld c,a         ; byte received
  ld a,b
  or a           ; already saw input?
  ld b,c         ; keep the first byte
  jr z,drTail
  ld b,1         ; mark multiple bytes
  jr drTail

drEnd:
  ld a,b         ; NZ if any input
  or a
  ret

; A key within some 40 ms. Z for none.

soon:
  ld b,40        ; a ms each

; A key within B polls. Z for none.

within:
  push bc
  call poll
  pop bc
  or a
  ret nz         ; a key came
  djnz within    ; until B is zero
  ret

; Poll the console without echo.

poll:
  ld e,$FF       ; input request

conOut:
  ld c,6         ; direct console
  jp BDOS

cancel:
  call CRLF
  ld a,(Action)
  or a           ; DEL or transfer?
  ld de,StopMsg
  jr nz,.stop
  ld de,NoDel    ; DEL did nothing

.stop:
  jp fileFail    ; fail for &

; The target name is fixed for a single
; file or taken from each source.

transfer:
  call fileNext
  jp fileEnd

fileNext:
  call loadName  ; current source
  call UNAMBIG   ; a raw question mark
  ld de,BadName  ; would match others
  jp c,fileFail
  ld a,(ByName)
  or a
  jr nz,.check   ; explicit name
  ld hl,FCBONE+1
  ld de,Target+1    ; keep target drive
  ld bc,11
  ldir           ; full stem and type

.check:
  ld hl,FCBONE   ; source drive
  ld de,Target
  xor a
  ld (Local),a   ; copy by default
  ld a,(de)
  cp (hl)        ; same volume?
  jr nz,.open    ; across drives
  ld a,(Action)
  dec a          ; MOVE on one drive
  ld (Local),a
  ld b,11        ; compare names

.same:
  inc hl         ; next source byte
  inc de
  ld a,(de)
  cp (hl)        ; including type
  jr nz,.open    ; distinct files
  djnz .same
  ld de,SameFile    ; identical names
  jp fileFail

.open:
  call DOSSEQ    ; open before make
  DB 15*2        ; source
  inc a
  jp z,readFail  ; missing or damaged
  ld a,(Action)
  cp 2           ; moving?
  jr nz,.dest    ; allow read-only
  ld hl,FCBONE+9
  bit 7,(hl)     ; source protected?
  jp nz,srcLock
  ld hl,FCBONE
  call notRun

.dest:
  ld de,Target   ; probe all extents
  call exists
  ld (Replace),a    ; zero if absent
  jr z,.ready
  call DRENT     ; matching entry
  ld de,9
  add hl,de      ; type attribute
  bit 7,(hl)
  jp nz,readOnly    ; protected file
  ld hl,Target
  push hl
  call notRun    ; or stop here
  pop hl
  ld a,(All)
  or a
  jr nz,.aside   ; already answered
  call showName  ; identify conflict
  ld de,RepAsk
  call ask       ; replace or stop
  jp c,another   ; N skips this one

.aside:
  ld hl,OldName  ; a free backup name
  call tempName
  ld hl,CFCB
  ld de,Backup   ; keep backup name
  ld bc,12
  ldir           ; drive and name

.ready:
  ld a,(Local)   ; rename in place?
  or a
  jr nz,place    ; no data copy
  ld a,(Replace)
  or a
  jr z,.direct   ; target absent
  ld hl,NewName
  call tempName  ; stage separately
  jr .make

.direct:
  ld hl,Target
  ld de,CFCB     ; use final name
  ld bc,12
  ldir           ; drive and name

.make:
  xor a
  ld (CFEX),a    ; first extent
  ld (CFCB+32),a    ; first record
  call DOSSEQ    ; make output
  DB 22*2+1
  inc a
  jr nz,.made    ; directory entry
  ld a,h         ; extended error?
  or a
  jp nz,diskFail
  ld de,DirFull  ; no free entry
  jp destFail

; Read exactly the snapshot size.
; Premature EOF also means failure.

.made:
  ld hl,(FCBONE+33)
  ld (Left),hl   ; records to go
  ld a,(FCBONE+35)
  or a
  jp nz,badRead  ; beyond capacity

.record:
  ld hl,(Left)   ; remaining records
  ld a,h
  or l
  jr z,.close    ; includes empty
  dec hl
  ld (Left),hl   ; consume one
  call DOSSEQ
  DB 20*2        ; source to DMA
  or a
  jp nz,badRead  ; error or early EOF
  call DOSSEQ
  DB 21*2+1      ; DMA to output
  or a
  jr z,.record   ; next record
  jp noWrite

.close:
  call DOSSEQ    ; close output
  DB 16*2+1
  inc a
  jp z,noClose   ; remove on failure
  ld a,(Replace)
  or a
  jr z,placed    ; final name already

; Hold an old target aside only while
; placing a closed copy or renaming.
; No new entry needed for local MOVE.

place:
  ld a,(Replace)
  or a
  jr z,.put      ; no old target
  ld de,Target   ; old destination
  ld hl,Backup
  call rename    ; hold aside
  jr z,restore   ; undo a part rename

.put:
  ld de,CFCB     ; staged copy
  ld a,(Local)
  or a
  jr z,.go       ; use closed copy
  ld hl,FCBONE+1
  ld de,Target+1
  ld b,11        ; retain attributes

.attr:
  ld a,(hl)
  and $80        ; from the source
  ld c,a
  ld a,(de)
  or c           ; new name, old bits
  ld (de),a
  inc hl
  inc de
  djnz .attr
  ld de,FCBONE   ; local source

.go:
  push de        ; its present name
  ld hl,Target
  call rename    ; set final name
  pop hl
  jr z,.undo
  ld a,(Replace)
  or a
  jr z,placed    ; no backup
  ld de,Backup
  ld c,19        ; delete backup
  call BDOS
  inc a
  jr z,bakFail   ; report its name
  jr placed

; A rename writes one entry at a time.
; Take back those already written.

.undo:
  ld de,Target
  call rename    ; to its present name

; Recover the original name if held.
; With no error and nothing renamed, the
; old file never left its name.

restore:
  ld a,(Replace)
  or a
  jr z,noPlace   ; nothing held
  ld de,Backup
  ld hl,Target
  call rename    ; put old file back
  jr nz,noPlace
  ld a,h         ; extended error?
  or a
  jr nz,bakFail

noPlace:
  ld de,MoveFail    ; placement failed
  ld a,(Local)
  or a
  jp nz,destFail    ; keep local source
  jr discard     ; remove staged copy

placed:
  ld hl,Target
  call showName  ; destination
  call CRLF
  ld hl,FCBONE+33
  call RECB      ; records to bytes
  call PUTNT     ; decimal count
  ld de,BYTESM
  call PUTS      ; include units
  ld a,(Action)
  cp 2
  jr nz,another  ; COPY complete
  ld a,(Local)
  or a
  jr nz,another  ; already renamed
  call DOSSEQ    ; only after close
  DB 19*2        ; delete the source
  inc a
  jr nz,another  ; source removed
  call CRLF
  ld de,DelFail  ; delete refused
  call PUTS
  ld de,Both
  jp fileFail

; Step to the next name.

another:
  ld hl,(Here)   ; current node
  ld de,16       ; fixed stride
  add hl,de
  ld (Here),hl
  ld de,(DNEXT)  ; past last node
  or a
  sbc hl,de      ; Z ends the batch
  ret z          ; typed or DIR
  call CRLF      ; between results
  jp fileNext

%INCLUDE "SHELLOP2.ASM"
