; A stem alone. Build one reusable
; zeroed SVC FCB. The FCB tail,
; PROJECT and its end word follow one
; another.

; Resolve the launch drive once, before
; any guest can change the default or
; reuse page zero. The stop byte and
; service FCB travel with the session.

named:
  ld a,($0050)   ; PZLDRV, FCB drive
  or a
  jr nz,.home
  ld c,25        ; current disk, 0=A
  call BDOS
  inc a
.home:
  ld (LIVEFCB),a
%IF Tbug
  ld (TbExt),a
%ENDIF
  ld hl,OVTYPE
  ld de,LIVEFCB+9
  ld bc,3
  ldir

  xor a
  ld (LIVEFCB-1),a ; clear stop
  ld b,24

.clear:
  ld (de),a
  inc de
  djnz .clear    ; DE=PROJECT
  ld hl,FCBONE+1
  ld c,8         ; environment stem
  ldir
  ld (de),a      ; no runnable image
  inc de
  ld (de),a
  di             ; foreground only
  ld hl,LIVEEND+256
  ld (LIVEBASE),hl

; The fixed context fits below this
; stack by construction. Record both
; root and current ownership once.

  dec h          ; Stack below target
                 ; limit.
  ld sp,hl
  jp liveRun     ; overlay disposable
