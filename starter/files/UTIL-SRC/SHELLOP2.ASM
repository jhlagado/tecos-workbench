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

bakFail:
  ld hl,Backup
  call showName  ; recovery name
  ld de,OldKept
  jr fileFail

; Report the failing operation.

noWrite:
  ld de,DiskFull
  cp 2           ; no free block
  jr z,discard
  ld de,DirFull
  cp 1           ; extent unavailable
  jr z,discard
  ld de,WriteErr    ; other write error
  jr discard

badRead:
  ld hl,FCBONE   ; the source failed
  ld de,ReadErr  ; incomplete input
  jr discName

noClose:
  ld de,CloseErr

; Remove the output. Close it first, to
; publish its allocations before freeing
; them. DE is the cause, and HL the file
; it names.

discard:
  ld hl,Target

discName:
  push hl
  push de
  call DOSSEQ    ; publish the output
  DB 16*2+1
  call DOSSEQ    ; delete it
  DB 19*2+1
  pop de
  pop hl
  inc a          ; FF means failure
  jr nz,nameFail
  ld hl,CFCB     ; report leftover
  ld de,DelFail
  jr nameFail

srcLock:
  ld de,Locked
  jr srcFail

readFail:
  ld de,ReadErr  ; open failed

srcFail:
  ld hl,FCBONE
  jr nameFail

diskFail:
  ld a,h
  cp 2           ; protected drive?
  jr z,readOnly
  ld de,DiskErr  ; other disk error
  jr fileFail

readOnly:
  ld de,Locked

destFail:
  ld hl,Target

nameFail:
  push de        ; keep cause
  call showName
  call CRLF
  pop de

fileFail:
  call PUTS      ; describe failure

failEnd:
  call failCode  ; set FF00h

fileEnd:
  ld e,0         ; normal handling
  call errMode
  jp BDONE       ; resume shell

; Start a row, with errors returned.

errOn:
  call CRLF
  ld e,$FF

errMode:
  ld c,45        ; set error mode
  jp BDOS

; Rename DE to HL. Z on failure.

rename:
  push de        ; old FCB
  ex de,hl
  ld bc,16
  add hl,bc      ; second half
  ex de,hl
  ld c,12        ; drive and name
  ldir
  pop de         ; first half again
  ld c,23        ; rename all extents
  call BDOS
  inc a          ; FF means failure
  ret

; Search every extent, including files
; without extent zero. Z means absent.

exists:
  push de        ; probe FCB
  ex de,hl
  ld bc,12       ; offset of EX
  add hl,bc
  ld (hl),'?'    ; match any extent
  pop de
  ld c,17        ; search first
  call BDOS
  inc a          ; slot plus one
  ret nz         ; found
  ld a,h         ; extended error?
  or a
  ret z          ; absent
  jr diskFail

; Find a free name in CFCB. At most
; 512 entries, so three digits suffice.

tempName:
  ld a,(Target)
  ld (CFCB),a    ; destination drive
  ld de,CFCB+1
  ld bc,11       ; name template
  ldir

.try:
  ld de,CFCB
  call exists    ; already in use?
  ret z          ; free name
  ld hl,CFCB+8   ; units digit

.digit:
  inc (hl)       ; next candidate
  ld a,(hl)
  cp '9'+1       ; decimal carry?
  jr c,.try
  ld (hl),'0'    ; reset this digit
  dec hl         ; next higher place
  jr .digit

OldName:  DB    "SHELL000BAK"
NewName:  DB    "SHELL000TMP"
UseDel:   DB    "DEL pattern$"
UseCopy:  DB    "COPY source dest$"
UseMove:  DB    "MOVE source dest$"
NoMatch:  DB    "No matches$"
BadName:  DB    "Invalid name$"
FilesOn:  DB    " files on $"
DelAsk:   DB    CR,LF,"Enter delete$"
RepAsk:   DB    CR,LF,"Enter replace"
          DB    CR,LF,"N skip$"
AllTxt:   DB    "  A all$"
SerAsk:   DB    CR,LF,"Y then $"
ArmTxt:   DB    "Y",CR,LF
          DB    "Enter confirms"
NlTxt:    DB    CR,LF,"$"
EscTxt:   DB    CR,LF,"Esc cancel$"
NoDel:    DB    "0 deleted",CR,LF
StopMsg:  DB    "Cancelled$"
Deleted:  DB    " deleted$"
DelFail:  DB    "Delete failed"
          DB    CR,LF,"$"
SameFile: DB    "Same file$"
DirFull:  DB    "Directory full$"
DiskFull: DB    "Disk full$"
DiskErr:  DB    "Drive error$"
Locked:   DB    "Read-only$"
Running:  DB    "Script is running$"
ReadErr:  DB    "Read"
FailMsg:  DB    " failed$"
WriteErr: DB    "Write failed$"
CloseErr: DB    "Close failed$"
MoveFail: DB    "Rename failed$"
OldKept:  DB    CR,LF,"Old file kept$"
Both:     DB    "Both files"
Remain:   DB    " remain$"
