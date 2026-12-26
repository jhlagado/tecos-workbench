; The resident document code follows
; the resident data. The start-up part
; follows it, where the shadow screens
; will be.

%INCLUDE "pdoc.asm"
%INCLUDE "docseek.asm"
%INCLUDE "rowmove.asm"
%INCLUDE "sel.asm"
%INCLUDE "edits.asm"
%INCLUDE "ram.asm"

; The startup overlay uses the future
; shadow-screen storage. run calls it
; before render overwrites that storage.
; This file defines startup variables,
; execution order and command-tail
; parsing. The remaining parts are in
; startprj.asm, startses.asm and
; startplc.asm.

; Writes RST 1 to RST 5 for TED's most
; called routines, each call one byte
; where a CALL is three, and RST 5's
; whole 16-bit compare. They are the
; running program's: TED saves nothing,
; and the warm boot it ends with, or
; the one a chain goes through, sweeps
; them (Origo KD-434). Runs from entry,
; while this overlay is whole. Changes
; BC, DE, HL.

rstIn:
  ld hl,rstImg
  ld de,$0008
  ld bc,40       ; The five slots whole.
  ldir
  ret

; The five slots as TED puts them: each
; routine's first instructions, or all
; of TRACAL, then a jump on, and the
; compare whole.

rstImg:

; RST 1, 0008h: trmRaw.

  ld (TrmSav),hl
  jp trmRaw
  DS rstImg+8-$

; RST 2, 0010h: staByt.

  ld c,a
  ld a,(Columns)
  jp staByt
  DS rstImg+16-$

; RST 3, 0018h: TRACAL, whole.

  ld de,TraFcb
  jp callBdos
  DS rstImg+24-$

; RST 4, 0020h: docReaBy.

  push hl
  ld de,(PdLs)
  jp docReaBy
  DS rstImg+32-$

; RST 5, 0028h: HL less DE, carry clear
; first. HL is the difference; the
; flags are SBC's.

  or a
  sbc hl,de
  ret
  DS rstImg+40-$

; staRtup validates the command tail
; before file access or build-result
; processing. An invalid tail ends the
; run at that point. Takes the command
; tail. Returns carry with an error
; code in A on failure, or carry clear
; with the file loaded. Changes all
; registers.

staRtup:
  call stTail    ; Takes the line number
                 ; out of the tail.
  call preCom    ; Edit's own check of
                 ; what is left.
  ret c          ; Carry: refused, and
                 ; no file has been
                 ; touched.
  call stSes     ; The record every
                 ; later step reads.
  call stRes     ; After the session,
                 ; whose flags it
                 ; changes.
  call stChos    ; The file, its line
                 ; and the message.
  call stDrvs    ; The session's drive,
                 ; into the Fcb.
  call stRun     ; A run key's program
                 ; may take over here.
  call loadFile  ; The chosen file, or
                 ; an empty buffer.
  jp c,stLoaf    ; Message and session
                 ; are dealt with there.
  ld hl,Fcb
  call pdPrep
  jp c,stLoaf
  call pdBind    ; The loaded file is
                 ; the document's piece.
  ld a,(StSta)   ; The message chosen
                 ; above, the file now
                 ; in.
  ld (Status),a
  call stPlac    ; Line, column or saved
                 ; place in the text.
  call stLdrv    ; The load drive, now
                 ; that StLine is free.
  call stWait    ; Only after a run
                 ; key's program.
  xor a          ; This start has used
                 ; the place flag.
  ld (SesFl2),a
  call stZfil    ; The record's bytes in
                 ; their final form.
  call stSwer    ; Writes the session,
                 ; then drops TED.ERR.
  or a
  ret

; Only probe after the program output
; and its wait. B=0 moves the cursor
; on 6.12. On 6.11 it just checks that
; the display accepts rows. A claimed
; display can refuse them.
; Set the edit limit below the stack.
; Reserve a shown screen for byte
; output only. Changes AF, BC, DE, HL.

stRoom:
  ld a,(TrmIch)
  or a
  jr z,.bytes
  ld a,(ABIMIN)
  cp 11
  jr c,.bytes
  ld bc,TN_ROW   ; B=0, C=service.
  ld de,0
  call TEC_SVC
  jr c,.bytes
  ld a,(ABIMIN)
  ld (TrmIch),a
  ld de,STASIZ
  jr .limit

.bytes:
  ld de,TOPRES

.limit:
  ld hl,(BDOSVEC)
  rst $28
  jp docSetLi

; stSwer writes the session before
; deleting TED.ERR. If the write fails,
; TED.ERR remains for the next startup.
; Deleting it first could make the saved
; building flag indicate success after
; a reset. Takes nothing. Changes A,
; BC, DE, HL.

stSwer:
  call sesWrf
  ld a,(Status)  ; sesWrf left STASES
                 ; here if the write
                 ; failed.
  cp STASES      ; The write's failure
                 ; shows as this
                 ; message.
  ret z          ; TED.ERR stays, read
                 ; again at the next
                 ; start.
  ld a,(StErrf)
  or a           ; No TED.ERR this
                 ; start, so nothing to
                 ; delete.
  ret z
  ld hl,ErrTyp   ; TED.ERR, whose
                 ; result the session
                 ; now holds.
  jp stDel       ; Returns to stSwer's
                 ; caller.

; stZfil pads unused session-text bytes
; with ^Z. Takes nothing. Changes A, B,
; DE, HL.

stZfil:
  ld a,(SesTln)
  ld e,a         ; The length as an
                 ; offset into the text.
  ld d,0
  ld hl,SesTxt   ; The text's field in
                 ; the record.
  add hl,de      ; HL at the first byte
                 ; after the text.
  ld b,a
  ld a,SOTMAX    ; The bytes left of the
                 ; 46.
  sub b
  ret z          ; A full text leaves
                 ; none.
  ld b,a

; One ^Z for each byte left.

.zfi1:
  ld (hl),$1A    ; ^Z marks the rest of
                 ; the field as unused.
  inc hl
  djnz .zfi1
  ret

; A run key's build came back good: the
; program runs, then TED. A name on the
; tail or a failed build ends the run
; key. Takes nothing.
; Returns only if the run isn't due or
; the chain was refused, with StSta set
; in that case. Changes A, BC, DE, HL.

stRun:
  ld hl,SesFlg   ; The flags, kept in HL
                 ; through the tests.
  bit 6,(hl)     ; Run pending?
  ret z          ; No run was asked for.
  res 6,(hl)     ; Used once, whatever
                 ; comes of it.
  ld a,(StTail0)
  or a           ; A name on the tail
                 ; ends it.
  ret nz         ; stRun returns and the
                 ; named file opens.
  bit 0,(hl)     ; The result: a failed
                 ; build shows its
                 ; error.
  ret z          ; Bit 0 clear: the
                 ; build failed.
  set 7,(hl)     ; The next TED waits
                 ; for a key before it
                 ; draws.
  call sesWrf    ; On disk before the
                 ; chain, for the next
                 ; TED.
  ld hl,SesBlt   ; The name of what was
                 ; built.
  ld (ScratchA),hl
  call stLdrv    ; The load drive, for
                 ; this chain alone.
  ld hl,StTplr   ; Code 2: the name
                 ; without its type.
  ld de,Dma      ; Function 47 takes its
                 ; line from the Dma.
  call bldTxt
  ld hl,StTplt   ; The way back after
                 ; the program.
  call bldTxt    ; Then !TED, to come
                 ; back.
  ld c,47        ; Doesn't return unless
                 ; it refuses.
  call callBdos  ; Function 47 uses the
                 ; line at the Dma.

; Refused: the work file opens, with
; the message.

  ld hl,SesFlg   ; The wait flag was set
                 ; for the program's
                 ; end.
  res 7,(hl)     ; No program ran, so
                 ; there is nothing to
                 ; read.
  xor a          ; StLine's high byte
                 ; back to 0 for stPlac.
  ld (LdrVl),a
  ld a,STACHA    ; The message for the
                 ; first draw.
  ld (StSta),a
  ret

; After Run, waits for a key before the
; draw, so that the program's output can
; be read. Takes nothing. Changes A, BC,
; DE, HL.

stWait:
  ld hl,SesFlg
  bit 7,(hl)     ; The wait flag, set by
                 ; the run key's start.
  ret z          ; Not after a run: no
                 ; wait.
  res 7,(hl)     ; It holds for this
                 ; start alone.
  ld de,StWatx   ; The prompt Press a
                 ; key, at the cursor.
  ld c,9         ; Print to the $.
  call callBdos
  call reaBytLo
  cp 27
  ret nz
  jp escDrain    ; Discard the key.
