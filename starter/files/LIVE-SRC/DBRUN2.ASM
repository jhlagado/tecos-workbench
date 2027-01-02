bpOut:
  xor a          ; None overwritten
  ld (OwAt+1),a  ; yet.
%IF Tbug
  ld hl,ActN
  ld a,(hl)      ; How many.
  or a           ; None?
  ret z          ; Nothing to do.
  ld (hl),0      ; Empty the list.
%ELSE
  ld a,(ActN)    ; How many.
  or a           ; None?
  ret z          ; Nothing to do.
%ENDIF
  ld b,a         ; Count.
  ld c,a         ; The last entry's
  add a,a        ; last byte: three
  add a,c        ; bytes each.
  ld hl,ActList-1
  call addA

; One breakpoint, from the last.

.one:
  ld c,(hl)      ; The byte it replaced.
  dec hl
  ld d,(hl)      ; Its address.
  dec hl
  ld e,(hl)
  dec hl         ; The entry before.
  ld a,(de)      ; Still the breakpoint?

; The loader sets the vector here.

  cp RSTOP       ; Test.
  ld a,c
  jr z,.put      ; Yes: put that back.
  ld (OwAt),de   ; No: the program wrote
                 ; here,
  ld a,(de)      ; and its byte stays.

; Write the byte.

.put:
  ld (de),a      ; Restored.
  djnz .one      ; All.
%IF Tbug == 0
  xor a          ; The list is empty.
  ld (ActN),a    ; Kept.
%ENDIF
  ret            ; Return.

; Add the permanent breakpoints to the
; active list.

actPerm:
  ld hl,BpTab    ; The table.
  ld b,NBP       ; All slots.

; One slot.

.one:
  call ldDE      ; Its address,
  push hl        ; zero when free.
  ex de,hl
  ld a,h         ; Free?
  or l           ; Test.

; Add it.

  call nz,actAdd
  pop hl         ; The next slot.
  djnz .one      ; All.
  ret            ; Return.

; Execute DJNZ $, JR $, JR cc,$ and JP $
; here: a successor equal to PC cannot
; carry a breakpoint. No carry when done
; without running; carry when the
; instruction must run.
; Out carry.

selfStep:
%IF Tbug
  ld hl,(SucRec+2)
  call cpPc
  scf
  ret nz
%ELSE
  ld hl,(RegPC)  ; PC.

; The first successor.

  ld de,(SucRec+2)
  or a           ; Clear carry.
  sbc hl,de      ; The same?
  scf            ; No: run it.
  ret nz         ; Return.
%ENDIF

; The flow.

  ld a,(DecFlow)
  cp 5           ; DJNZ?
  jr nz,.loop    ; No.
  ld hl,RegBC+1  ; B.
  dec (hl)       ; Count down.
  ret nz         ; Still looping: done,
                 ; no carry.

; Fall through to the next instruction.

.next:

; PC plus the length.

  ld hl,(SucRec+4)
  ld (RegPC),hl  ; Is PC.
  or a           ; Done.
  ret            ; No carry.

; A return, JR $, JP $ or a condition:
; taken or not?

.loop:
%IF Tbug
  sub 9          ; A return to PC, as
  cp 3           ; when a recursive
  jr nc,.jumps   ; call returns to the
  dec a          ; address O stops at,
  jr nz,.pop     ; is no loop. RET cc?
  call condTrue  ; Taken?
  jr nc,.next    ; No: on.

.pop:
  ld hl,(RegSP)  ; Pop the return
  inc hl         ; address, which is
  inc hl         ; PC.
  ld (RegSP),hl
  or a           ; Done.
  ret            ; No carry.

; JR $, JP $ or JR cc,$.

.jumps:
  cp $FB         ; JR cc (4-9)?
  jr z,.cond     ; Test it.
  cp $F9         ; JP cc (2-9)?
  jr nz,.self    ; No: JR $ or JP $.
%ELSE
  cp 9           ; A return to PC, as
  jr c,.jumps    ; when a recursive
  cp 12          ; call returns to the
  jr nc,.jumps   ; address O stops at,
  cp 10          ; is no loop. RET cc?
  jr nz,.pop     ; No: taken.
  call condTrue  ; Taken?
  jr nc,.next    ; No: on.

.pop:
  ld hl,(RegSP)  ; Pop the return
  inc hl         ; address, which is
  inc hl         ; PC.
  ld (RegSP),hl
  or a           ; Done.
  ret            ; No carry.

; JR $, JP $ or JR cc,$.

.jumps:
  cp 4           ; JR cc?
  jr z,.cond     ; Test it.
  cp 2           ; JP cc?
  jr nz,.self    ; No: JR $ or JP $.
%ENDIF

; The condition, from F.

.cond:
  call condTrue  ; Taken?
  jr nc,.next    ; No: on.

; Taken: forever.

.self:
  pop hl         ; Leave step1 too: it
                 ; stopped.
  call refuse    ; Say so, to step1's
                 ; caller.
  ISTR "loops on itself"

; Print the message after the call and
; return to the caller's caller with
; carry: a step or a check that stops
; there.
; Out carry.

refuse:
  pop hl         ; The message.
  call istr      ; Printed.
  scf            ; Refused.
  ret            ; To the caller's
                 ; caller.

; Carry when DecRec's condition holds in
; the saved F.
; Out carry.

condTrue:

; 0-7: NZ Z NC C PO PE P M.

  ld a,(DecCond)
  ld b,a         ; Keep it.
  srl a          ; The flag:
  ld hl,CcFlag   ; Z, C, P/V or S.
  call addA

; Is it set?

  ld a,(RegAF)   ; F.
  and (hl)       ; The flag.
  jr z,.clear    ; Clear.
  ld a,1         ; Set.

; A is 1 when set.

.clear:
  xor b          ; Odd conditions want
                 ; it set:
%IF Tbug
  rra
  ccf
  ret
%ELSE
  and 1          ; matching
  ret nz         ; is "true" when they
                 ; differ.
  scf            ; Matched.
  ret            ; Carry.
%ENDIF

; The flag each condition pair tests: Z,
; C, P/V, S.

CcFlag:   DB    $40,$01,$04,$80

; Fn+5 runs from PC to a permanent
; breakpoint or an exit, stepping off a
; breakpoint at PC first. In Code with
; the selection moved off PC, it runs to
; the selected line instead.

lcdRun:
  ld a,(LcdView)
  or a
  jr nz,.run     ; Not Code.
  ld a,(CdFree)
  or a
  jr z,.run      ; The selection is PC.
  call markCode
  jr c,.run
  call cdType
  jr c,.run
  call cpPc
  jp nz,lcdHere

.run:
  call cdFollow
  call cgFree    ; ActList takes the row
                 ; buffer.
  call bpAtPc    ; A breakpoint at PC?
  jr nc,.bps     ; No.
  call stepInto  ; One step, off the
                 ; breakpoint.
  jr c,showStop  ; The step stopped
                 ; elsewhere.

; Only the permanent breakpoints.

.bps:
  ld hl,0        ; actAdd takes no stop
                 ; at 0000h.
  call runTo
  jp coTest

; Fn+8: one step into calls, then the
; stop display.

lcdStep:
  call cdFollow
  call stepInto  ; Step.
