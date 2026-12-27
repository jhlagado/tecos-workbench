; CMDR's range marks, included by cmdr.asm.
; Shift with Up or Down opens a range
; at the current file, the anchor, then
; moves. The marks become those from
; before the range plus every file from
; the anchor to the cursor, so moving
; back retracts the range and restores
; each file it leaves. Any other key
; closes the range. Escape clears the
; active panel's marks.

; Use the same movement as an unshifted
; key, including page and list ends.

shMove:
  push af
  call anchor
  pop bc         ; B the key
  ret z          ; no files
  ld a,b
  sub SHIFT
  ld hl,MoveTab
  call keyIn

; The marks from Base, then the files
; from the anchor to the cursor marked.

range:
  call mrkHL
  ex de,hl
  ldir           ; the marks before
  rst panLd
  ld de,(Anc)
  rst subDE
  add hl,de
  jr c,.mark     ; cursor the lower
  ex de,hl       ; anchor the lower

.mark:
  push hl
  push de
  call markAt
  or (hl)
  ld (hl),a      ; file HL marked
  pop de
  pop hl
  rst subDE
  ret z          ; the higher end
  add hl,de
  inc hl
  jr .mark

; Open a range unless one is open:
; the cursor its anchor, the marks
; kept in Base. Z: no files.

anchor:
  rst panLd
  ret z          ; no files
  ld a,(AncOn)
  or a
  ret nz         ; open already
  ld (Anc),hl    ; the cursor
  call mrkHL
  ldir
  or h           ; NZ, A nonzero
  ld (AncOn),a
  ret

; HL: IX's marks, 64 bytes, in BC.
; DE: Base.

mrkHL:
  ld l,(ix+PMRK)
  ld h,(ix+PMRK+1)
  ld de,Base
  ld bc,64
  ret

; Escape: no marks. Every reading of a
; directory comes here too.

escKey:
  call stale     ; every row changes
  call mrkHL
  ld b,c
  jp zero
