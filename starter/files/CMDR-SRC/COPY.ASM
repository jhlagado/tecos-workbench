; CMDR's verified copy of one file,
; included by cmdr.asm after its notes,
; whose table these continue. C and
; M copy each file of a batch here,
; to the other panel's volume under
; the same name. A name typed for it
; is used instead, for one file.
; Replacement needs consent and a
; verified copy before removal.
;
; CMDR checks both volumes, the user,
; the listed size, a name without ?,
; a writable destination and that
; NAME.$$$ is free, hidden or not.
; A move also needs a writable source
; volume and file.
; CMDR writes NAME.$$$, closes and
; flushes it, compares every record
; and both ends with the source, then
; renames it and flushes again. A
; failure leaves any NAME.$$$ named
; on row 2, and Split name says the
; rename stopped part way.

  DB "Many mark",'s'+80h
  DB "Same fil",'e'+80h
  DB "Read-onl",'y'+80h
  DB "Exist",'s'+80h
  DB "Dir ful",'l'+80h
  DB "Disk ful",'l'+80h
  DB "Write fai",'l'+80h
  DB "Bad cop",'y'+80h
  DB "Split nam",'e'+80h
SaveMsg:  DB    "Save",'d'+80h
ClipTx:   DB    "Copie",'d'+80h
  DB "Move",'d'+80h
  DB "Delete",'d'+80h
  DB "Rename",'d'+80h
  DB "Bad nam",'e'+80h
  DB "Too bi",'g'+80h

NMANY     EQU   11
NSAMEF    EQU   12
NRO       EQU   13
NEXIST    EQU   14
NSKIP     EQU   $7F        ; never shown
NDIRF     EQU   15
NFULL     EQU   16
NWRIT     EQU   17
NBAD      EQU   18
NSPLIT    EQU   19
NCOPY     EQU   21         ; plus Op
NMOVED    EQU   22
NDELD     EQU   23
NRENAM    EQU   24
NBADN     EQU   25
NBIG      EQU   26

; Records the buffer at WsEnd must
; hold: the copy's chunks and later
; the other panel's marked names.

NEED      EQU   (CAP+1)*11/128+1

; Check the first source before asking.
; A split rename may lack extent zero.

writable:
  call volOK
  ret c

srcCheck:
  call srcNm
  call wild
  ret c
  ld hl,Nm
  call seek      ; any surviving extent
  ret c
  ld a,NGONE
  scf
  ret z

; Check every matching entry before
; an earlier one can be changed.

entryRW:
  ld a,b
  rrca
  rrca
  rrca           ; 32 bytes an entry
  add a,LOW(DEFDMA+9)
  ld l,a
  ld h,0
  ld a,(hl)
  rla            ; T1: read-only
  ld a,NRO
  ret c
  ld c,18        ; next matching entry
  call seekDo
  ret c          ; read error
  jr nz,entryRW
  ret

; Only Delete asks before the batch.

ask:
  call writable
  ret c
  call verb
  call what
  call one
  ld de,Scr+40
  ld hl,DelOneTx
  jr z,.count    ; one file
  ld hl,FirstTx

.count:
  push af
  call text
  pop af
  call nz,srcAt

; Row 1 names IX's volume and row 3 the
; keys. IX: the active panel after.
; Only a batch replacement offers N
; to skip or A for the whole batch.

yesNo:
  ld de,Scr+20
  call volTag
  call act
  ld a,(Bat)     ; zero until after Delete
  or a
  jr z,.plain
  ld de,Scr+40
  ld hl,AllTx
  call text

.plain:
  call entRow
  call freshKey

.key:
  call getKey
  call upper
  cp CR
  ret z
  ld b,a
  cp ESC
  ld a,NCANC
  jr z,.no
  ld a,(Bat)
  or a
  jr z,.key
  ld a,b
  cp 'N'
  jr z,.skip
  cp 'A'
  jr nz,.key
  ld (All),a
  ret            ; NC from cp

.skip:
  ld a,NSKIP

.no:
  scf
  ret

; Clear Scr but for the operation's
; verb. DE: the cell for its file.

verb:
  call clrScr
  ld a,(Op)
  add a,3        ; Copy, Move
  cp 5
  jr c,.word
  sub 6
  and 6          ; 6 Delete, 0 Rename

.word:
  ld hl,Verbs    ; in the key bar
  call textA
  inc de
  ret

; DNm is on the other panel's volume:
; ask before replacing it, or not after
; an A. NC for Enter or A. CY: A is NSKIP
; for N, which keeps the file and goes
; on, NCANC for Escape. Keys typed
; before the question are dropped.

askRep:
  ld a,(All)
  or a
  ret nz         ; NC
  ld hl,ReplTx
  call title     ; Replace
  ld hl,DNm
  call nameAt
  call other
  jr yesNo

; At DE "on", then IX's drive and
; label.

volTag:
  ld hl,OnTx
  call text
  ld a,SPACE
  push ix
  pop hl
  jp volName

; At DE the name of (Src) or, for more
; than one, the count and files.

what:
  call one
  jp z,srcAt
  ld hl,(Total)
  call numL
  ld hl,Files
  jp text

; HL in decimal at DE, left past it.

numL:
  push de
  ld de,NumTx+5
  ld c,0
  call putNum
  ld hl,NumTx+4
  set 7,(hl)     ; its last digit
  ex de,hl
  pop de
  jp text

; Z when (Total) is one file.

one:
  ld hl,(Total)
  dec hl
  ld a,h
  or l
  ret

; Copy (Src) of the active panel to
; the other one. A: the note. From
; the make on, a failure closes what
; it can, names what is left and
; reads the other panel again.

copy:
  call user      ; and the DMA
  call roomy
  ret c          ; too little
  call other
  ld a,(ix+PDRV)
  ld (Dd),a
  call ident
  jp nz,.gone
  call wrOK
  ret c          ; read-only
  call act
  ld a,(ix+PDRV)
  ld (Sd),a
  call ident
  jp nz,.gone
  ld a,(Op)
  or a
  jr z,.vol      ; a copy only reads
  call wrOK
  ret c          ; the source's too

.vol:
  call oneVol
  jr nz,.src     ; two volumes
  ld a,(Op)
  or a
  ld a,NSAMEF
  ret nz         ; a move: F2 renames

; The file as listed: its name, then
; its size from the BDOS. On one
; volume, or for a chord, DNm is set.

.src:
  push af        ; Z: one volume
  call srcNm     ; HL: its end record
  pop af
  push hl
  jr z,.alt
  call mods
  jr nz,.alt     ; a name typed
  ld hl,Nm
  ld de,DNm
  rst name11    ; the same name

.alt:
  ld hl,Tmp
  ld de,Dollar
  ld bc,DNm
  call altOf     ; NAME.$$$ or $$0
  call wild
  call nc,srcOpen
  pop hl
  ret c          ; A: its note
  ld a,(Op)
  or a
  jr z,.size
  call roFile
  ret c

.size:
  call sizeAt
  ret c          ; A: its note

; Check for a clash in any extent,
; SYS or not. Only a writable file on
; another volume can be replaced.

  xor a
  ld (Repl),a
  ld hl,DNm
  call absent
  jr nc,.tmp
  cp NEXIST
  scf
  ret nz         ; a failed search
  call oneVol
  ld a,NEXIST
  ret z          ; no Replace on one
  call entryRW
  ret c
  call absTmp    ; can stage the copy?
  ret c
  call askRep
  ret c          ; N or Escape
  ld a,1
  ld (Repl),a    ; Y: after the copy
  call draw      ; the panels again
  call step

; Both volumes may have changed while
; the question waited.

  call other
  call ident
  push af
  call act
  pop af
  jr nz,.gone
  call ident
  jr nz,.gone

.tmp:
  call absTmp
  ret c
  jr tryMk

.gone:
  ld a,NGONE
  ret
