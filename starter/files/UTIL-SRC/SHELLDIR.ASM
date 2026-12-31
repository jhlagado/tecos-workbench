; SHELL.COM's DIR, with each file's size
; in bytes, and the numbers it prints.
; Included by shell.asm, which enters
; CMDDIR with HL after its word.

; DIR
; [d:][name] lists each match not
; hidden, one a row: its name and its
; size, the maximum end record times
; 128. An extent prepass builds a
; transient name/size table in the TPA,
; then two output passes list the rows.
; Then the count and bytes, free space
; by BDOS 46, and the drive's volume.

; The pattern into CFCB, on the drive
; named or the current one. The totals
; and the marks start clear.

UseDir:   DB    "DIR [pattern]$"

CMDDIR:
  ld de,UseDir
  call args
  cp '/'
  jp z,OVBAD
  call DIRPAT    ; the pattern
  ld a,(CFCB)    ; the drive named
  dec a          ; A: is 1, to 0
  jp p,DR3       ; a drive named
  call curDrive

DR3:
  ld (DDRV),a
  inc a          ; from 1
  ld (CFCB),a    ; named, from 1

  call scanDir   ; all extents

; Pass A lists, from its first entry,
; each file whose name is not marked:
; one entry, RC records. Pass B uses
; the table's maximum. Each pass is one
; search: nothing between its matches
; calls the BDOS but for the console.

DRPASS:
  call DOSSEQ    ; BDOS 17
  DB 17*2+1      ; the first match
  jr DRN0

DRNEXT:
  call DOSSEQ    ; BDOS 18
  DB 18*2+1      ; the next match

DRN0:
  inc a          ; FFh: the end
  jp z,DRPEND    ; this pass ends
  call DRENT     ; HL: the entry
  jr c,DRNEXT    ; SYS: passed over
  push hl
  call HBIT
  and (hl)       ; NZ: marked
  pop hl
  ld a,(DPASS)
  jr z,DRN1      ; unmarked: pass A's
  xor 1          ; marked: pass B's

DRN1:
  or a           ; pass A's file?
  jr nz,DRNEXT   ; the other pass's

; The file's name into FCBONE, and its
; records into FCBONE's random record:
; RC in pass A, the maximum in pass B.

  push hl        ; the entry
  ld a,(CFCB)    ; its drive
  ld (FCBONE),a  ; FCBONE's drive
  inc hl
  ld de,FCBONE+1
  ld bc,11
  ldir           ; the name
  pop hl         ; the entry
  ld a,(DPASS)
  or a
  jr nz,DRN2     ; pass B
  ld de,15       ; to RC
  add hl,de
  ld a,(hl)      ; RC: its records
  ld hl,0
  ld (FCBONE+33),a
  ld (FCBONE+34),hl
  jr DRN3        ; listed

DRN2:
  call DAGGET    ; the table's maximum

; A row: the complete filename, the
; size eight wide, and the size into
; DTOT.

DRN3:
  call dirRow    ; first row is ready
  ld hl,(dirEnd)
  push hl
  call DRNAME
  pop hl
  ld a,h
  or l
  jr z,.bytes
  ld (RowAt),hl
  set 7,(hl)     ; markable row
  call DAGFIND   ; DKEY from HBIT
  jp c,badPick
  ld hl,(DNUM)
  add hl,hl
  ld bc,RowMap
  add hl,bc
  ld (hl),e      ; DE: matched node
  inc hl
  ld (hl),d
  call dirPlace

.bytes:
  ld hl,FCBONE+33
  call RECB      ; EHL: its bytes
  push hl
  ld bc,(DTOT)   ; into DTOT
  add hl,bc
  ld (DTOT),hl
  ld a,(DTOT+2)
  adc a,e        ; the high byte
  ld (DTOT+2),a
  pop hl
  call PUTNUM    ; eight wide
; The pointer needs one column.
; Drop one leading blank in a view.
  ld de,DIGB
  call dirChk
  jr z,.size
  ld a,(de)
  cp SPACE
  jr nz,.extra
  inc de
  ld a,(de)
  cp SPACE
  jr z,.size

.extra:
  push de        ; long size field
  ld a,SPACE     ; extra mark cell
  call dirA
  pop de

.size:
  call dirStr
  ld hl,(DNUM)
  inc hl
  ld (DNUM),hl   ; one more shown
  jp DRNEXT      ; the next match

DRPEND:
  call scanOK
  ld hl,DPASS
  ld a,(hl)
  inc (hl)       ; pass B next
  or a
  jp z,DRPASS    ; after pass A

; The count, the bytes, then the free
; space and the drive's volume: with
; none shown, "0 files, 0 bytes".

  call dirRow    ; the summary row
  ld hl,(DNUM)   ; files shown
  ld e,0
  call dirNum     ; the count
  ld de,FILESM   ; plural
  ld hl,(DNUM)
  dec hl
  ld a,h
  or l
  jr nz,DRD1     ; more than one
  ld de,FILEM    ; singular

DRD1:
  call dirStr      ; file or files
  ld hl,(DTOT)   ; the total
  ld a,(DTOT+2)
  ld e,a
  call dirNum     ; the bytes
  call narrow    ; short unit on LCD
  ld de,BYTESM
  jr nc,.unit    ; room for bytes
  ld de,ShortB

.unit:
  call dirStr
  call dirNL     ; the free row
  call SETDMA
  ld a,(DDRV)
  ld e,a         ; the drive
  ld c,46        ; 46: free records
  call BDOS      ; at 0080h
  ld hl,DEFDMA   ; its 24 bits
  call RECB      ; in bytes
  call dirNum
  call narrow
  ld de,FREEM
  jr nc,.wide    ; fits on one row
  ld de,ShortF
  call dirStr
  call curDrive
  ld hl,DDRV
  cp (hl)
  jr z,.view
  call anyFile
  jr nz,.view    ; no spare row
  call dirNL
  jr .drive      ; new row

.wide:
  call dirStr

.drive:
  ld a,(DDRV)
  ld e,a
  call dirChk
  jr nz,.label
  call PDRIVE    ; console d:NAME
  jp BDONE

; TN_PRMPT writes to the console.
; For a view, find the mounted label
; and omit spaces as the prompt does.

.label:
  ld a,e
  add a,'A'
  call dirA
  ld a,':'
  call dirA
  call viewVol
  jr c,.view
  ld hl,CdLabel
  ld b,11
  call dirTrim

.view:
  jr dirNew

; Carry below 29 columns. Serial is 80.

narrow:
  call svcInfo
  ld a,l         ; display width
  or a
  ret z          ; serial
  cp 29
  ret

ShortB:   DB    " B$"
ShortF:   DB    " free$"
FILESM:   DB    " files, $"
FILEM:    DB    " file, $"
BYTESM:   DB    " bytes$"
FREEM:    DB    " free on $"

; The operand at HL, past spaces, into
; CFCB as a pattern, every name if none,
; then the line's CR LF. A bad name or
; text after it is refused.

DIRPAT:
  ld de,CFCB     ; the pattern
  call PNAME
  call ENDCHK    ; nothing after it
  call dirStart  ; choose output
  ld hl,CFCB+1   ; the name's first
  ld a,(hl)
  cp SPACE       ; none given?
  ret nz         ; a name given

dirAll:
  ld b,11

DR1:
  ld (hl),'?'    ; every name
  inc hl
  djnz DR1       ; all 11
  ret

; DIRPAT already started the first row.

dirRow:
  call anyFile
  ret z          ; no files yet
  jp dirNL

; Spare bytes before DHEAD. Zero
; selects BDOS. At most 512 entries
; of up to 21 bytes plus the summary fit
; below the 512 node pointers.
; The viewer's place is the nine bytes
; before the volume's row or its CR.

ViewAt    EQU   STKTOP
Rows      EQU   ViewAt+32
; Keep the map just below SVCFLOOR
; so the largest directory and the
; volume list fit even at that limit.

RowMap    EQU   $7A00-1024

dirEnd    EQU   DBASE+32
RowAt     EQU   DBASE+54

dirStart:
  ld hl,0
  ld (dirEnd),hl
  call vLocal
  jp z,CRLF
  ld hl,(6)
  ld de,RowMap+1024
  or a
  sbc hl,de
  jp c,CRLF
  ld hl,Rows
  ld (dirEnd),hl
  ret

; Clear the prompt or the last command,
; then show the rows. The ROM leaves its
; window up in mode 6, so a key without
; an action here changes nothing.

dirNew:
  call dirChk
  jp z,BDONE     ; keep MENU return
  call dirDrop
  call putCls

dirView:
  ld a,(ABIMIN)
  sub 18
  jr c,.older
  add a,2        ; 6.18 takes mode 2
  cp 4           ; 6.19 keeps its place
  jr c,.mode
  ld a,6         ; 6.20 gives all keys

.mode:
  push af
  call volHead
  call anyFile
  ld hl,Rows-22
  jr z,.list     ; empty: on heading
  dec hl
  ld (hl),CR     ; start on first file

.list:
  pop bc
  call dirShow
  jr c,.done
  cp '0'
  jr z,.done
  cp '1'         ; Fn+1 on any row
  jp z,dirHelp
  cp '7'
  jr z,.volume
  cp 9
  jr z,.volume
  ld d,a
  ld a,b
  or c
  ld a,d
  jr nz,.file
  cp '9'
  jp z,dirMenu   ; no file named
  cp 9           ; Enter on the heading
  jr nc,dirView

.volume:
  jp browse

.file:
  dec bc         ; skip header
  cp '5'
  jp z,dirBatch
  cp '6'
  jp z,dirBatch

.one:
  ld hl,(DNUM)
  scf
  sbc hl,bc
  jp nc,dirOpen
  cp '9'
  jp z,dirMenu
  ld a,(ABIMIN)
  cp 18          ; totals: stay in DIR
  jr nc,dirView
  jr .done

; ABI 6.15 shows text. 6.16 and 6.17
; add a list, but no heading or marks.

.older:
  ld b,0
  add a,2        ; carry from 6.16
  jr nc,.text
  call anyFile
  jr z,.text
  inc b

.text:
  push bc        ; keep the mode
  ld hl,Rows
  call dirShow
  pop de
  jr c,.done
  dec d          ; keep Enter in A
  jr z,.one

.done:
  call putCls
  jp BDONE       ; text has no choice

; The preview was left empty. Without a
; kept place the prompt comes back.

dirBack:
  ld a,(ABIMIN)
  cp 19
  jp nc,dirNew
  jp BDONE

dirShow:
  ld de,(dirEnd)
  ld ix,DirKeys
  ld c,TN_VIEW
  jp TEC_SVC

; What the last row says on the volume,
; a file and the totals, 20 cells each.

DirKeys:  DB    "Enter: change volume"
          DB    "Fn+1 Help   Esc Exit"
          DB    "Up/Dn scroll Esc end"

; Reserve one row before the files.
; The longest label fills it exactly.
; Turn trailing spaces into CRs, which
; the viewer ignores, so a short label
; does not pan.

volHead:
  call viewVol
  jp c,badPick
  ld de,Rows-22
  ld hl,VolTitle
  ld bc,8
  ldir
  add a,'A'
  call volPut    ; DE ends at Rows
  dec de         ; the LF

.trim:
  dec de
  ld a,(de)
  cp SPACE
  ret nz         ; colon stops it
  ld a,CR
  ld (de),a
  jr .trim

VolTitle: DB    "Volume: "

dirNum:
  call PUTNUM
  ex de,hl

dirStr:
  call dirChk
  jp z,PUTS
  ex de,hl

.copy:
  ld a,(hl)
  cp '$'
  jr z,.end
  ldi
  jr .copy

.end:
  ld (dirEnd),de
  ret

dirTrim:
  ld a,(hl)
  and $7F
  cp SPACE
  call nz,dirA
  inc hl
  djnz dirTrim
  ret

; The viewer needs only LF, which leaves
; room for the volume list after the
; longest directory.

dirNL:
  call dirChk
  ld a,CR
  call z,dirA
  ld a,LF

; Preserve BC and HL for name fields.

dirA:
  ld e,a
  push hl
  call dirChk
  jr z,.print
  ld (hl),e
  inc hl
  ld (dirEnd),hl
  pop hl
  ret

.print:
  pop hl
  jp PUTC

dirChk:
  ld hl,(dirEnd)
  ld a,h
  or l
  ret

; Build the table before any file
; changes. A disk error in the final
; search ends the command.

scanDir:

; The table empty: its 128 bucket
; heads null, and DNODE, just past
; them, the next free node.

  ld hl,ViewAt+1    ; no kept place
  ld b,8
  xor a

.place:
  ld (hl),a
  inc hl
  djnz .place
  ld hl,DHEAD    ; B=0: 256 bytes

DRZ0:
  ld (hl),a      ; null bucket links
  inc hl
  djnz DRZ0      ; HL ends at DNODE
  ld (DNEXT),hl  ; no node taken

; No file shown, no bytes, pass A first
; and no name marked: DNUM to HMAP's
; end cleared, DIGB with them.

  ld hl,DNUM
  ld b,DCLR      ; DNUM to HMAP's end

DRH0:
  ld (hl),a      ; cleared
  inc hl
  djnz DRH0      ; each one

; The marks: every entry of the
; pattern, EX '?'. An entry past a
; file's first, EX or S2 nonzero, marks
; its name's hash: such a file may hold
; more than one entry. The same scan
; keeps each name's maximum end record
; in the table, under the same hash.

  ld a,'?'       ; '?' as EX:
  ld (CFEX),a    ; every extent
  call SETDMA
  call DOSSEQ    ; BDOS 17 on CFCB
  DB 17*2+1      ; the first entry

DRH1:
  inc a
  jr z,DRH3      ; the end
  call DRENT     ; HL: the entry
  call DAGKEY    ; its key, A its hash
  push hl        ; HL at EX
  ld c,a         ; the hash
  ld a,(hl)      ; EX
  inc hl
  inc hl         ; past S1
  or (hl)        ; EX or S2
  and $3F
  jr z,DRH2      ; a first entry
  ld a,c
  call HBITH     ; its name's mark
  or (hl)        ; marked
  ld (hl),a      ; set

DRH2:
  pop hl         ; at EX
  call DAGADD    ; its maximum
  call DOSSEQ    ; BDOS 18 on CFCB
  DB 18*2+1      ; the next entry
  jr DRH1

DRH3:
  xor a          ; EX 0:
  ld (CFEX),a    ; first entries

; Report a search that ended with an
; error in H. Z and NC without one.

scanOK:
  ld a,h
  or a
  ret z
  jp diskFail

; HL = match A's entry in the record at
; 0080h, A being its slot plus 1, and
; carry if its T2 marks it SYS, hidden.
; Changes DE.

DRENT:
  dec a          ; from 0
  rrca
  rrca           ; rotated right
  rrca           ; the slot times 32
  add a,LOW(DEFDMA)
  ld l,a
  ld h,0         ; in page zero
  add a,10       ; to T2, in the record
  ld e,a
  ld d,h
  ld a,(de)
  rla            ; carry: SYS
  ret

; HL = the byte in HMAP of the entry at
; HL's name, and A its bit, from
; DAGKEY's hash of its 11 bytes, so
; names that differ only in a digit
; fall on different marks. HBITH takes
; the hash in A. Changes BC and DE, and
; DKEY and DHASH.

HBIT:
  call DAGKEY    ; A: the hash

HBITH:
  ld c,a         ; the hash
  and 7          ; the bit number
  ld b,a
  inc b
  ld a,$80       ; rotated in below

HB2:
  rlca
  djnz HB2       ; bit hash AND 7
  ld b,a
  ld a,c
  rrca           ; hash/2
  rrca
  rrca
  and $0F        ; byte hash/8 AND 15
  ld hl,HMAP     ; 16 bytes
  add a,l
  ld l,a
  jr nc,HB3
  inc h          ; a carry into H

HB3:
  ld a,b         ; the bit
  ret

; EHL = 128 times the 24-bit count of
; records at HL, low byte first: its
; bytes, below 2 MiB. Changes AF, BC,
; DE and HL.

RECB:
  ld e,(hl)
  inc hl
  ld d,(hl)
  inc hl
  ld c,(hl)      ; CDE: the records
  xor a
  srl c
  rr d
  rr e
  rra            ; shifted right one
  ld l,a         ; and up a byte
  ld h,e
  ld e,d
  ret

; EHL in decimal with no leading
; spaces. Changes all.

PUTNT:
  call PUTNUM
  ex de,hl       ; DE: the first digit
  jp PUTS

; EHL into DIGB in decimal, eight wide
; with leading spaces, and HL at its
; first digit. Each digit is the
; remainder of a division by 10 in 24
; shifts, the quotient left in EHL and
; the digits' pointer on the stack.
; Changes all.

PUTNUM:
  push hl        ; the low 16 bits
  ld hl,DIGB
  ld b,8

PN0:
  ld (hl),SPACE  ; eight spaces
  inc hl
  djnz PN0
  ld (hl),'$'    ; then the end
  ex (sp),hl     ; the pointer kept

PN1:
  xor a          ; A: the remainder
  ld b,24        ; 24 bits

DV1:
  add hl,hl
  rl e
  rla            ; the next bit in
  cp 10
  jr c,DV2       ; no 10 in it
  sub 10
  inc l          ; a quotient bit

DV2:
  djnz DV1
  ex (sp),hl     ; HL: the pointer
  dec hl
  add a,'0'
  ld (hl),a      ; right to left
  ex (sp),hl     ; HL: the quotient
  ld a,h
  or l
  or e
  jr nz,PN1      ; more digits
  pop hl         ; the first digit
  ret

; Print FCBONE's masked filename in
; twelve columns: trim trailing
; base/type padding, use a dot only with
; a type, pad after the whole name.
; Keeps the FCB. Changes AF, BC, DE and
; HL.

DRNAME:
  ld c,12        ; whole filename width
  ld hl,FCBONE+1
  ld b,8
  call DRTRIM    ; right padding only
  call DRPART    ; consume printed width
  ld hl,FCBONE+9
  ld b,3
  call DRTRIM    ; right padding only
  jr z,DRPAD     ; empty type: no dot
  ld a,'.'
  call dirA
  dec c          ; dot uses one column
  call DRPART    ; consume printed width

DRPAD:
  dec c          ; no padding at width 0
  ret m
  ld a,SPACE
  call dirA      ; BC preserves width
  jr DRPAD

; HL is a field start, B its positive
; width. Return B trimmed at the right,
; possibly zero, with HL and C kept.
; Z if B is zero.
; Attributes are masked before the space
; test. Changes AF and DE.

DRTRIM:
  push hl        ; keep field start
  ld e,b         ; bounded field width
  ld d,0         ; ignore old D
  add hl,de      ; start after the field

DRTR1:
  dec hl
  ld a,(hl)
  and $7F        ; type attributes too
  cp SPACE       ; only rightmost spaces
  jr nz,DRTR2    ; interior spaces stay
  djnz DRTR1     ; all spaces gives B=0

DRTR2:
  pop hl         ; start even when empty
  ret

; Print B masked bytes at HL; B=0 prints
; none. Advance HL and reduce C by the
; printed width. dirA keeps BC/HL.
; Changes AF and DE too.

DRPART:
  ld a,b
  or a           ; DJNZ(0) is not empty
  ret z          ; no speculative byte

DRPT1:
  ld a,(hl)
  and $7F        ; keep the old masking
  cp SPACE
  jr nc,.safe
  push hl        ; keep LF out of rows
  ld hl,(dirEnd)
  ld e,a
  ld a,h
  or l
  ld a,e
  pop hl
  jr z,.safe
  ld a,'?'

.safe:
  call dirA      ; keeps BC and HL
  dec c          ; interior spaces count
  inc hl
  djnz DRPT1     ; only trimmed prefix
  ret
