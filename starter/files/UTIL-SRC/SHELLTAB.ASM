; SHELL.COM's DIR table: each name's
; largest end record. Included by
; shell.asm.

; Private transient header, bucket heads
; and nodes. Each node has key[11],
; max[3], next[2]. DNEXT is the next
; free node: DNODE plus 16 times the
; names.
; The table lies in the TPA, which a
; service never takes below 7A00h, and
; holds 512 names, as many entries as a
; directory has, so it never fills.

DNEXT  EQU DBASE+2
DKEY   EQU DBASE+4
DCAND  EQU DKEY+11
DHASH  EQU DCAND+3
DLINK  EQU DHASH+1
DHEAD  EQU DBASE+64
DriveTxt EQU DHEAD+128
DNODE  EQU DHEAD+256

; HL is an entry/FCB, before its eleven
; name bytes. Write DKEY and DHASH, with
; attributes masked and the HMAP's
; rotate/XOR hash. Return HL at EX.
; Changes AF, BC and DE.

DAGKEY:
  inc hl         ; past user/drive byte
  ld de,DKEY     ; masked full identity
  ld b,11        ; all eight plus three
  xor a          ; same HMAP hash seed

DAK1:
  rlca           ; the hash's rotation
  ld c,a         ; hash across masking
  ld a,(hl)
  and $7F        ; attributes share keys
  ld (de),a
  xor c          ; hash is not identity
  inc hl
  inc de
  djnz DAK1      ; HL ends at EX
  ld (DHASH),a   ; bucket uses low seven
  ret

; HL is at EX. Write DCAND as unsigned
; 24-bit ((S2&63)*32+(EX&31))*128+RC. S1
; is ignored; RC is not clamped. Return
; HL at RC; changes AF, BC and DE.

DAGREC:
  ld a,(hl)
  and $1F        ; ignore reserved EX
  ld d,a
  ld e,0         ; EX bit 0 goes here
  srl d          ; EX bits 1..4
  rr e           ; EX bit 0 at bit 7
  inc hl
  inc hl
  ld a,(hl)
  and $3F        ; logical S2 bits
  rlca
  rlca
  rlca
  rlca
  ld c,a         ; swapped S2 nibbles
  and $F0        ; S2 low four in middle
  or d           ; disjoint EX bits
  ld d,a
  ld a,c
  and 3          ; S2 high two
  ld b,a         ; third record byte
  inc hl
  ld a,(hl)
  add a,e        ; unsigned RC, no clamp
  ld e,a
  jr nc,DAR1     ; no low-byte carry
  inc d          ; carry into middle
  jr nz,DAR1     ; middle did not wrap
  inc b          ; carry into high byte

DAR1:
  ld (DCAND),de  ; low and middle
  ld a,b         ; high byte, with
                 ; any RC carry
  ld (DCAND+2),a
  ret

; Look up DKEY/DHASH. NC: HL points at
; its maximum. C: DLINK is the empty
; head/next word for insertion. Changes
; AF, BC and DE.

DAGFIND:
  ld a,(DHASH)
  and $7F        ; 128 two-byte heads
  ld l,a
  ld h,0         ; unsigned hash index
  add hl,hl      ; word-sized heads
  ld de,DHEAD    ; head, not node
  add hl,de

DAF1:
  ld (DLINK),hl  ; empty link for insert
  ld e,(hl)
  inc hl
  ld d,(hl)
  ld a,d
  or e           ; a null link
  scf            ; missing
  ret z          ; DLINK is still empty
  ex de,hl       ; linked node address
  push hl        ; base if key differs
  ld de,DKEY
  ld b,11        ; hash is not identity

DAF2:
  ld a,(de)
  cp (hl)        ; all masked key bytes
  jr nz,DAF3     ; next in same bucket
  inc de
  inc hl         ; ends at maximum low
  djnz DAF2
  pop de         ; discard saved base
  ret            ; matched: Z and NC

DAF3:
  pop hl         ; back to node base
  ld de,14       ; its next-link word
  add hl,de
  jr DAF1

; Maximise the three-byte value at HL
; with the candidate at DE. Borrow runs
; low to high; INC and DJNZ keep carry.
; Equality may copy identical bytes.
; Changes AF, BC, DE and HL.

DAGMAX:
  push hl        ; destination low
  push de        ; candidate low
  ld b,3         ; little-endian 24 bits
  xor a          ; initial borrow clear

DAM1:
  ld a,(de)
  sbc a,(hl)     ; propagate borrow
  inc hl         ; INC16 keeps carry
  inc de         ; so does this INC16
  djnz DAM1      ; DJNZ keeps carry
  pop hl         ; source low again
  pop de         ; destination low again
  ret c          ; candidate was smaller
  ld bc,3        ; equality copy is safe
  ldir           ; maximum, never sum
  ret

; HL is an extent entry's EX, after
; DAGKEY. Coalesce its end record, or
; insert its full key. Changes AF, BC,
; DE and HL.

DAGADD:
  call DAGREC    ; exact extent end
  call DAGFIND
  ld de,DCAND    ; header candidate
  jr nc,DAGMAX   ; coalesce same key
  ld de,(DNEXT)  ; the new node
  ld hl,DKEY     ; key then candidate
  ld bc,14       ; leave link separate
  ldir           ; filled before linked
  xor a          ; null new tail
  ld (de),a
  inc de
  ld (de),a
  inc de         ; the next free node
  ld hl,(DNEXT)  ; the new node
  ld (DNEXT),de
  ex de,hl       ; DE: the new node
  ld hl,(DLINK)  ; empty head/next word
  ld (hl),e      ; publish filled node
  inc hl         ; the link's high byte
  ld (hl),d      ; full sixteen-bit link
  ret

; Read FCBONE's marked-name maximum into
; its random-record bytes. A literal
; question mark keeps BDOS size's
; wildcard meaning. A marked name was
; put in the table by the same search.
; Changes AF, BC, DE and HL.

DAGGET:
  ld hl,FCBONE
  call DAGKEY    ; from copied anchor
  ld hl,DKEY     ; already masked
  ld b,11        ; literal wildcard test

DAGQ:
  ld a,(hl)
  cp '?'         ; raw wildcard anchor
  jr z,DAGWILD   ; not an exact-key size
  inc hl
  djnz DAGQ
  call DAGFIND   ; the marked key
  ld de,FCBONE+33
  ld bc,3        ; random record width
  ldir           ; maximum to caller FCB
  ret

; Maximise over the keys matching
; DKEY's masked wildcard pattern, which
; matches its own key at least. Writes
; FCBONE's random record; changes AF,
; BC, DE and HL.

DAGWILD:
  xor a          ; empty maximum
  ld (FCBONE+33),a
  ld (FCBONE+34),a
  ld (FCBONE+35),a
  ld hl,DNODE    ; not bucket heads

DAW1:
  ld de,(DNEXT)  ; the nodes' end
  or a
  sbc hl,de
  ret z          ; every node seen
  add hl,de      ; the node again
  push hl        ; node base for advance
  ld de,DKEY     ; wildcard pattern
  ld b,11        ; same width as BDOS

DAW2:
  ld a,(de)
  cp '?'
  jr z,DAW3      ; one-position wildcard
  cp (hl)        ; other bytes exact
  jr nz,DAWNEXT  ; not this full key

DAW3:
  inc hl
  inc de
  djnz DAW2      ; all eleven must match
  ex de,hl       ; candidate is node max
  ld hl,FCBONE+33
  call DAGMAX    ; unsigned maximum

DAWNEXT:
  pop hl         ; node base
  ld de,16       ; fixed node stride
  add hl,de
  jr DAW1

; DIR has finished with the hash table.
; Use the same 8.3 key as marked
; actions. Keep the scratch name clear
; of DNEXT and dirEnd during gather.

pickName  EQU   DBASE+34
pickType  EQU   pickName+16
pickMod   EQU   pickName+18

; Fn+1 needs no file. Edit the command
; with the cursor at its end.

dirHelp:
  ld hl,helpPick

pickEdit:
  ld a,2

pickAct:
  ld (pickMod),a
  jr pickCmd

; MENU on the volume row or the totals
; takes the drive on display.

dirMenu:
  xor a
  ld (pickName+2),a
  call pickDrv

runMenu:
  ld hl,menuPick

runNow:
  xor a          ; run directly
  jr pickAct

dirOpen:
  ld (pickMod),a
  call rowNode
  call chkNode
  call pickDrv
  ld a,(pickMod)
  cp '2'
  jr c,.enter
  ld hl,renPick
  jr z,pickEdit
  ld hl,viewPick
  cp '3'
  jr z,runNow
  ld hl,tedPick
  cp '4'
  jr z,runNow
  cp '8'
  ld hl,delPick
  jr z,pickEdit
  cp '9'
  jr z,runMenu
  jp dirView     ; no other key

.name:
  ld hl,namePick
  jr pickCmd

; Enter edits the command and Ctrl
; runs it. Shift edits the name.

.enter:
  bit 0,a
  jr nz,.name
  xor 2          ; 2 edits, 0 runs
  ld (pickMod),a
  ld hl,runTypes
  call pickFind
  jr nc,.name
  call pickRead
  jr c,pickRO
  call pickFind
  jr nc,pickCmd

pickRO:
  ld hl,viewPick

; Expand every dollar sign before
; presenting or running any command.
; Match Commander's 39-byte limit.

pickCmd:
  ld de,SH_LINE
  ld b,40
  ld c,0         ; no command yet

.next:
  ld a,(hl)
  inc hl
  cp TAB
  jr nz,.test
  ld a,SPACE

.test:
  cp SPACE
  jr c,.done
  cp $7F
  jp nc,badPick
  cp SPACE
  jr nz,.copy
  inc c
  dec c
  jr z,.next

.copy:
  cp '$'
  jr nz,.one
  push hl
  ld hl,pickName

.sub:
  ld a,(hl)
  inc hl
  or a
  jr z,.back
  call pickPut
  jr .sub

.back:
  pop hl
  jr .next

.one:
  call pickPut
  jr .next

.done:
  ld a,c
  or a
  jr z,pickRO
  ld (SH_LEN),a
  call putCls
  ld a,(pickMod)
  or a
  jr z,pickRun
  call PROMPT
  ld a,(pickMod)
  call readBuf
  ld a,(SH_LEN)
  or a
  jp z,dirBack   ; Esc: rows remain

; Keep DIR's place over a program: the
; file's name, DIR's drive and pattern,
; the prompt's drive and its row, from
; 1. The line may hold programs, built-ins
; or both. A list opens only with no
; script and no line from BDOS 47, so
; SH_SFCB is free.

pickRun:
  ld bc,(ViewAt+4)
  ld (RetRow),bc
  dec bc
  call rowNode
  ld de,RetName
  ld bc,11
  ldir
  ld hl,CFCB
  ld c,12        ; RetPat is next
  ldir
  ld a,(CURDSK)  ; and RetDrv
  ld (de),a
  ld a,RET_SET
  ld (SH_SOFF),a
  jp runPick

; After a program, open on the file it
; was run from, or on its old row or the
; last one if that name has gone. Leave
; the first file to the viewer, with the
; volume's row above it. DKEY is the
; name just listed at RowAt.

dirPlace:
  ld a,(SH_SOFF)
  cp RET_DIR
  ret nz
  ld hl,DKEY
  ld de,RetName
  ld b,11

.same:
  ld a,(de)
  cp (hl)
  inc hl
  inc de
  jr nz,.other
  djnz .same
  ld a,b         ; found: look no more
  ld (SH_SOFF),a
  jr .put

.other:
  ld hl,(RetRow)
  ld de,(DNUM)
  scf
  sbc hl,de
  ret c          ; past the old row

.put:
  ld hl,(DNUM)
  ld a,h
  or l
  ret z
  inc hl
  ld (ViewAt+4),hl
  ld hl,(RowAt)
  ld (ViewAt),hl
  ld (ViewAt+2),hl
  ret            ; scanDir cleared rest

; DIR's drive before the filename.

pickDrv:
  ld a,(DDRV)
  add a,'A'
  ld l,a
  ld h,':'
  ld (pickName),hl
  ret

; HL: the node of row BC, from 0.

rowNode:
  ld hl,RowMap
  add hl,bc
  add hl,bc
  ld e,(hl)
  inc hl
  ld d,(hl)
  ex de,hl
  ret

pickPut:
  ld (de),a
  inc de
  inc c
  djnz pickOK

badPick:
  ld sp,STKTOP
  call putCls
  ld de,PickErr
  jp ERRMSG

pickOK:
  ret

; Read SYSTEM's associations in
; the current user area. Restore DMA
; after the last sequential read.
; CFCB, the nodes, rows and map stay
; for a return to DIR. The text and its
; end mark lie below the map: 512 rows
; of 21 bytes, sizes to 8 MiB, and 56
; of totals end lower. Only a malformed
; directory reaches it, and is refused.

ExtBuf    EQU   RowMap-1025

pickRead:
  ld hl,(dirEnd)
  ld de,ExtBuf
  or a
  sbc hl,de
  jr nc,badPick
  ld hl,ExtFile
  ld de,FCBONE
  call sysFile
  call DOSSEQ
  DB 15*2
  inc a
  scf
  ret z
  ld hl,ExtBuf
  ld b,8

.read:
  push bc
  push hl
  ex de,hl
  ld c,26
  call BDOS
  call DOSSEQ
  DB 20*2
  pop hl
  pop bc
  or a
  jr nz,.last
  ld de,128
  add hl,de
  djnz .read
  ld bc,1024
  dec hl
  ld a,LF
  cpdr
  jr nz,.cut
  inc hl

.cut:
  inc hl
  xor a

.last:
  ld (hl),$1A
  push af
  call SETDMA
  pop af
  cp 2
  ccf
  ld hl,ExtBuf
  ret

; The name at HL on SYSTEM into the FCB
; at DE, ready to open.

sysFile:
  ld a,(SH_SYS)
  ld (de),a
  inc de
  ld bc,11
  ldir
  xor a
  ld b,24

.zero:
  ld (de),a
  inc de
  djnz .zero
  ret

; Match an entire suffix or *.
; Carry means no matching line.

pickFind:
  ld de,(pickType)
  ld a,(hl)
  cp '*'
  jr nz,.key
  inc hl
  jr .eq

.key:
  ld a,(de)
  or a
  jr z,.eq
  ld a,(hl)
  cp 'a'
  jr c,.cmp
  cp 'z'+1
  jr nc,.cmp
  and $5F

.cmp:
  ex de,hl
  cp (hl)
  ex de,hl
  jr nz,.skip
  inc hl
  inc de
  jr .key

.eq:
  ld a,(hl)
  cp '='
  inc hl
  ret z
  dec hl

.skip:
  ld a,(hl)
  inc hl
  cp $1A
  scf
  ret z
  cp LF
  jr nz,.skip
  jr pickFind

ExtFile:  DB    "TECOS   EXT"
runTypes: DB    "COM=",LF,"CMD=",LF
          DB    "MN3=",LF,"SVC=",$1A
renPick:  DB    "MOVE $ $",0
helpPick: DB    "HELP DIR",0
menuPick: DB    "MENU $",0
tedPick:  DB    "TED $",0
delPick:  DB    "DEL $",0

; Keep these two together: VIEW's rule
; ends with the bare filename rule.

viewPick: DB    "VIEW "
namePick: DB    "$",0
PickErr:  DB    "Cannot use command$"
