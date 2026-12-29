; The editor's line selection and its
; clipboard, included by cmdr.asm. Shift
; with Up or Down selects whole lines
; from the line it began on to the
; cursor's. Share CLIP.TXT on SYSTEM.

; SH_SYS is the shell's FCB drive.

CbSys     EQU   $BE51
CbName:   DB    "CLIP    TXT"
CbNew:    DB    "CLIP_NEWTMP"
CbOld:    DB    "CLIP_OLDTMP"

; Either remaining name may hold
; extents of an interrupted rename.

clCheck:
  ld a,(CbSys)
  dec a
  ld (Dd),a
  ld hl,CbNew
  call absent
  ret c
  ld hl,CbOld
  jp absent

; Shift extends from the same line
; with every movement.

selKeep:
  ld hl,SelOn
  ld (hl),1
  inc hl
  ld a,(hl)      ; SelWas
  or a
  ret nz         ; its first line stands
  call curOff
  ld (SelOff),hl
  ret

; HL = bytes before the gap.

gapLen:
  ld hl,(Gap)
  jr subBuf

; HL = the cursor's line's start as an
; offset into the text.

curOff:
  call gapSt

; HL as an offset into the text, DE its
; start. Z: at the start, CY: before.

subBuf:
  ld de,(Buf)
  rst subDE
  ret

; The lines selected before this key,
; or the cursor's line. The gap moves
; to their end. HL: their start.

span:
  call curOff
  ex de,hl       ; DE: the cursor's
  ld hl,(SelOff)
  ld a,(SelWas)
  or a
  jr nz,.two
  ld h,d
  ld l,e         ; one line

.two:
  rst subDE
  add hl,de
  jr c,.lo       ; HL first, DE last
  ex de,hl

.lo:
  push hl
  ld hl,(Buf)
  add hl,de
  call subGap
  jr c,.at       ; the cursor's line
  ld bc,(Tail)
  add hl,bc      ; past the gap
  call goto

.at:
  call nextLn    ; HL: the line after
  call goto
  pop de
  ld hl,(Buf)
  add hl,de
  ret

; Backspace deletes selected lines.

delSpan:
  call mayCut
  ret c          ; viewing
  call span

cutAt:
  call subGap
  add hl,de
  ret z          ; no bytes to cut
  ld (Gap),hl    ; into the gap
  ex de,hl
  ld hl,(Top)
  rst subDE
  jr c,.done
  xor a          ; the top row went too
  ld (Row),a
  call reTop

.done:
  jp changed

; Restore the gap and the selection
; on failure. span moves only forwards.

clipCut:
  call mayCut
  ret c
  call clipOut
  ret c
  jr cutAt

clipSay:
  call findBack
  ld hl,ClipNo
  jp msgNo

clipOut:
  call ownClip
  jr z,clipSay
  call clCheck
  jr c,clipSay
  ld a,(Dd)
  call softA
  jr c,clipSay
  ld a,(CbSys)
  ld (Clip),a    ; the drive written
  ld hl,CbNew
  ld c,22
  call nameDo
  jr c,clipSay
  ld hl,(Gap)
  push hl
  call span
  push hl
  ld de,DEFDMA

.byte:
  push de
  call subGap
  add hl,de
  pop de
  jr z,.end
  ld a,(hl)
  inc hl
  cp LF
  jr nz,.put
  ld a,(Eol)
  dec a
  ld a,LF
  jr nz,.put
  call cbEnd
  jr .sent

.put:
  call cbPut

.sent:
  jr nc,.byte
  jr .abort

.end:
  pop bc
  push bc
  sbc hl,bc
  jr z,.abort
  add hl,bc
  dec hl
  ld a,(hl)
  cp LF
  call nz,cbEnd
  jr c,.abort

.pad:
  ld a,EOF
  call cbPut
  jr c,.abort
  ld a,e
  cp LOW(DEFDMA)
  jr nz,.pad
  call seal
  jr c,.drop
  call clipSwap
  jr c,.failed
  ld hl,ClipTx
  call setMsg
  pop hl
  pop de
  ret

.abort:
  call seal

.drop:
  ld hl,CbNew
  call del

.failed:
  pop de
  pop hl
  call goto

  jp clipSay

; A character typed with lines selected
; replaces them with a line holding it.

typeOver:
  push af
  call mayCut
  jr c,.no       ; viewing
  call span      ; HL: their start
  push hl
  ex de,hl
  ld hl,(Tail)
  rst subDE      ; the gap without them
  ld a,(Eol)
  inc a
  ld e,a         ; it and a line end
  ld d,0
  rst subDE
  pop hl
  jr c,.full
  call cutAt
  ld a,(Eol)
  ld hl,(Tail)
  dec hl
  ld (hl),LF     ; after the cursor
  dec a
  jr z,.end
  dec hl
  ld (hl),CR

.end:
  ld (Tail),hl
  pop af
  jp put

.full:
  ld hl,FullMsg
  ld (Msg),hl

.no:
  pop af
  ret

; swap checks both names after the
; flush. Never discard a partial swap.

clipSwap:
  ld hl,CbName
  call seek
  ret c
  jr z,.put
  ld hl,CbName
  ld de,CbOld
  call swap
  jr nc,.put
  cp 3           ; read-only file
  scf
  ret nz         ; keep both on I/O error
  ld hl,CbNew
  call del
  scf
  ret

.put:
  ld hl,CbNew
  ld de,CbName
  call swap
  ret c
  ld hl,CbOld
  jp del

; CR and LF, or byte A, to the record at
; DE, written when it fills. Keeps HL.
; CY: the write failed.

cbEnd:
  ld a,CR
  call cbPut
  ret c
  ld a,LF

cbPut:
  ld (de),a
  inc e
  jr z,.rec
  or a
  ret

.rec:
  push hl
  call dstWr
  pop hl
  ld de,DEFDMA
  neg
  ret

; Ctrl-V pastes CLIP.TXT's lines above
; the cursor's line with the text's own
; line ends. Too much, or a byte that
; is not text, pastes nothing.

clipIn:
  call mayCut
  ret c
  call gapSt
  call goto
  ld hl,(Gap)
  ld (SelOff),hl ; to take it back
  call clCheck
  jr c,.none
  ld hl,CbName
  ld c,15
  call nameDo
.none:
  ld hl,ClipNo
  jp c,.say
  ld c,0

.rec:
  push bc
  ld c,20
  call dstDo
  pop bc
  or a
  jr z,.got
  dec a
  jr z,.done     ; no more records
  jr .bad

.got:
  ld hl,DEFDMA

.byte:
  ld a,(hl)
  cp $1A
  jr z,.done
  ld b,c
  ld c,0
  cp CR
  jr nz,.lf
  inc c
  jr .line

.lf:
  cp LF
  jr nz,.char
  djnz .line
  jr .next

.line:
  call .newline
  jr .next

.char:
  cp TAB
  jr z,.out
  cp SPACE
  jr c,.bad
  cp DELCH
  jr nc,.bad

.out:
  call .emit

.next:
  inc l
  jr nz,.byte
  jr .rec

; A last line with no line end gets
; the text's.

.done:
  ld hl,(Gap)
  ld de,(SelOff)
  rst subDE
  ret z          ; nothing pasted
  add hl,de
  dec hl
  ld a,(hl)
  cp LF
  call nz,.newline
  jp changed

.newline:
  ld a,(Eol)
  dec a
  ld a,CR
  jr nz,.emit
  ld a,LF

; Byte A into the text. With no room
; the paste is taken back from here.

.emit:
  push hl
  ld b,a
  ld hl,(Gap)
  call subTail
  add hl,de
  jr nc,.full
  ld (hl),b
  inc hl
  ld (Gap),hl
  pop hl
  ld a,b
  cp CR
  ld a,LF
  jr z,.emit
  ret

.full:
  pop hl
  pop hl         ; and .emit's caller
  ld hl,FullMsg
  jr .undo

.bad:
  ld hl,ClipNo

.undo:
  ld de,(SelOff)
  ld (Gap),de

.say:
  jp setMsg

; A * in the last cell of Scr's row when
; the line at HL is selected.

selMark:
  ld a,(SelOn)
  or a
  ret z
  ex de,hl       ; DE: the line
  ld hl,(Gap)
  rst subDE
  ex de,hl
  jr nc,.off     ; before the gap
  call subTail
  ld de,(Gap)
  add hl,de      ; as with no gap

.off:
  call subBuf
  push hl        ; the line's offset
  call curOff
  ex de,hl
  ld hl,(SelOff)
  rst subDE
  add hl,de
  jr c,.ord
  ex de,hl

.ord:
  pop bc         ; HL first, DE last
  or a
  sbc hl,bc
  jr z,.in
  ret nc         ; before the first

.in:
  ex de,hl
  or a
  sbc hl,bc
  ret c          ; after the last
  ld hl,(EdCols)
  ld h,0
  ld de,Scr-1
  add hl,de
  ld (hl),'*'
  ret

ClipNo:   DB    "Clipboard erro",'r'+80h
