; The clipboard shares bank 4 with
; row operations. The FCB, record and
; read position survive bank changes.

CbFcb     EQU   TmpFcb
CbDma     EQU   OutBuf
CbHad     EQU   ClRec
CbCr      EQU   ClRec+1
CbPos     EQU   ClOff
%INCLUDE "clipio.asm"

; Hexadecimal listing, as displayed.
; Keep the mark on any failed write.

clCopy:
  call mkSpan
  ld a,h
  or l
  scf
  ret z
  call cbStart
  ret c
  xor a
  ld (ClErr),a
  ld (VwBase),a  ; hex to next draw
  ld hl,(EdFirst)
  call lsSeek
  ld hl,(EdRemove)

.line:
  ld a,h
  or l
  jr z,.end
  push hl
  call lnLoad
  call lnNext    ; Advance by original
                 ; length.

.again:
  call .render
  jr nc,.last

; Binary data can expand beyond a draft.
; Keep the definition on the first row.

  ld a,(LnFlags)
  and $3F
  cp $10         ; DB without references
  jr nz,.bad
  ld hl,LnLen
  ld a,(hl)
  sub 22         ; 10 label + 68 text
  jr c,.bad
  push hl
  push af
  ld (hl),22
  inc hl
  ld (hl),$10
  call .render
  call .emit
  pop af
  pop hl
  ld (hl),a
  inc hl
  inc hl         ; No label on later
                 ; rows.
  ld (hl),$FF
  inc hl
  ld (hl),$FF
  inc hl         ; Advance LnAddr.
  ld a,22
  add a,(hl)
  ld (hl),a
  jr nc,.again
  inc hl
  inc (hl)
  jr .again

.bad:
  pop hl
  jr .abort

.last:
%IF Tbug
  call nz,.emit  ; Skip empty rows.
%ELSE
  jr z,.bad      ; Empty would copy 256.
  call .emit
%ENDIF
  pop hl
  dec hl
  jr .line

.render:
  ld hl,LineBuf
  jp lnRender

.emit:
  ld b,a

.char:
  ld a,(hl)
  call cbPut
  jr c,.error
  inc hl
  djnz .char
  call cbEnd
  ret nc

.error:
  ld a,1
  ld (ClErr),a
  ret

.end:
  ld a,(ClErr)
  or a
  jr nz,.abort
  call cbFinish
  ret c
  xor a
  ld (VwMkOn),a
  ret

.abort:
  jp cbAbort

; Check character set and every row
; length before inserting any rows.
; The native assembler commits one
; line at a time. Retain a rejected
; draft, still hex, and report any
; partial paste.

clPaste:
  xor a
  ld (ClErr),a   ; no accepted rows
  ld (EdDec),a   ; hex rows
  call cbOpen
  jr c,clBad
  ld b,0

.check:
  push bc
  call cbGet
  pop bc
  jr c,.end
  cp 9
  jr z,clTab
  cp 10
  jr nz,.byte
  ld a,b
  or a
  jr z,clBlank
  ld b,0
  jr .check

.byte:
  inc b
  ld a,TEXTMAX
  cp b
  jp c,tooLong
  jr .check

.end:
  or a
  jr nz,clBad
  call cbOpen
  jr c,clBad
  jr clLine

clNext:
  pop bc
  jr nc,.ok
  call edScr0
  ld a,(ClErr)
  or a
  ret z          ; keep native message
  jr clPart

.ok:
  xor a
  ld (VwEd),a
  ld (VwMkOn),a
  inc a
  ld (ClErr),a
  inc hl
  ld (VwSel),hl
  dec b
  ret nz

clLine:
  ld hl,0
  ld (EdLen),hl

.char:
  call cbGet
  jr c,.last
  cp 10
  ld b,1
  jr z,.put
  call edChar
  jr nc,.char
  jr clBad

.last:
  or a
  jr nz,clBad
  ld b,0

.put:
  ld a,(EdLen)
  or a
  ret z
  push bc
  ld a,ED_NEW
  ld (VwEd),a
  jp clOne

clTab:
  ld hl,TabMsg
  jr clMsg
clBlank:
  ld hl,BlankMsg
  jr clMsg
clBad:
  ld hl,ClipMsg
  ld a,(ClErr)
  or a
  jr z,clMsg
clPart:
  ld hl,PartMsg
clMsg:
  call msgStr
  or a
  ret

ClipMsg:  DB    "Clipboard error",0
TabMsg:   DB    "Tab in clipboard",0
BlankMsg: DB    "Blank clipboard row",0
PartMsg:  DB    "Partial paste",0
