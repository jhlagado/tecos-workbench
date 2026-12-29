; DO and LOOP take a test at one end.
; Modes 1 and 2 are bare, 3 and 4
; test on entry, 5 and 6 on return.

doRow:
  ld b,3
  cp $E4
  jr z,drTail
  ld b,5
drTail:
  inc hl
  rst $20
  or a
  jr z,drBare
  cp $E6         ; WHILE
  jr z,drCond
  inc b
  cp $E7         ; UNTIL
  jp nz,synErr
drCond:
  inc hl
  rst $20
  or a
  jp z,synErr
  jr drGo
drBare:
  srl b
drGo:
  push hl
  call setGo
  ld a,b
  ld (BlkMode),a
  cp 2
  jr z,drClose
  cp 5
  jr nc,drClose
  call blkPush
  ld a,(BlkMode)
  ld (ix+8),a
  ld de,(POS)
  ld (ix+9),e
  ld (ix+10),d
  call blkKey
  ld (ix+0),e
  ld (ix+1),d
  jr drCode
drClose:
  call blkTop
  ld a,(ix+8)
  and $7F        ; ignore count flag
  jp z,synErr
  dec a
  jr z,drCheck
  ld a,(BlkMode)
  cp 2
  jp nz,synErr
drCheck:
  call doSafe
  call blkBind   ; CONTINUE lands here
drCode:
  pop hl
  call genCtx
  push hl
  call blkTop
  call doGuard
  pop hl
  ld a,(BlkMode)
  cp 3
  jp nc,pIf
  dec a
  jp z,scan
  jr doBack

; Reuse the IF expression compiler.
; 3/5 WHILE jumps out on false.
; 4 UNTIL skips a forward exit JP.
; 6 UNTIL jumps back on false.

doFalse:
  cp 4
  jr z,dfSkip
  cp 6
  jr z,dfBack
  call blkTop
  call doExit
  jr dfSet
dfSkip:
  call blkKey
  call sKey
  call fnEnd
  jr dfSet
dfBack:
  call doStart
dfSet:
  ld (RGF),de
  ret
doDone:
  cp 3
  jp z,scan
  cp 6
  jp z,blkExit
  cp 5
  jr z,doBack
  call blkTop
  call doExit
  ld a,$C3
  rst $28
  ld de,(INSTMT) ; no statement since dfSkip
  call sKey
  call fnSetEnd
  jp scan
doBack:
  call doStart
  ld a,$C3
  rst $28
  jp blkExit
doStart:
  call blkTop
doAddr:
  ld e,(ix+9)
  ld d,(ix+10)
  ret
doExit:
  call exitKey
  jp fnEnd
exitKey:
  ld e,(ix+2)
  ld d,(ix+3)
  jp sKey

; EXIT and CONTINUE require DO.
; Keep the selector in B.

doStmt:
  sub $E7        ; EXIT 1, CONTINUE 2
  ld b,a
  inc hl
  rst $20
  cp $E4
  jp nz,synErr
  inc hl
  rst $20
  call endsT
  jp nz,synErr
  push hl
  call doFind
  jp z,synErr
  call doSafe
  push bc
  call doGuard
  pop bc
  call doFind
  dec b
  jr nz,dsCont
  call doExit
  jr dsJump
dsCont:
  ld e,(ix+0)
  ld d,(ix+1)
  call sKey
  call fnEnd
dsJump:
  ld a,$C3
  rst $28
  jp popNxt

; Find the nearest enclosing DO.
; Track unmatched FORs in that DO
; only. Keep classic code outside it
; independent of lexical nesting.

doFind:
  ld a,(BlkDepth)
dfLoop:
  or a
  ret z
  dec a
  push af
  call blkAt
  ld a,(ix+8)
  or a
  jr nz,dfFound
  pop af
  jr dfLoop
dfFound:
  pop de
  ret
; A named NEXT may discard several
; FORs. When the lexical count is
; only an upper bound, the generated
; guard checks the live frames.

doSafe:
  bit 7,(ix+8)
  ret nz
  ld a,(ix+11)
  or a
  jp nz,synErr
  ret
doFor:
  call doFind
  ret z
  ld de,(DoHook)
  ld a,d
  or e
  jr z,doRetry
  inc (ix+11)
  jp z,capacity
  ret
doNext:
  push de
  call doFind
  pop de
  ret z
  ld a,(ix+11)
  or a
  jp z,synErr
  dec (ix+11)
  jr z,dnClear
  dec b          ; named NEXT?
  ret nz
  set 7,(ix+8)
  ret
dnClear:
  res 7,(ix+8)
  ret

; Emit BC = first opcode of DO, DE =
; first byte past LOOP, CALL the one
; guard. Use pass 1's helper address
; in pass 2. IX may change on output.

; No FOR has a saved location in a
; DO unless compiled inside it. At
; the first such site restart pass 1
; once, before creating any output.
; Preserve FCBs, bridge name and CRC.
; Source buffer use invalidates the
; library record cache.

doRetry:
  ld a,(PASS)
  dec a
  jp nz,changed
  ld sp,STKTOP
  call closeSrc
  ld hl,(BcSum)
  push hl
  ld hl,WORKBASE
  ld de,WORKBASE+1
  ld bc,STKBASE-WORKBASE-1
  ld (hl),0
  ldir
  pop hl
  ld (BcSum),hl
  ld a,$FF
  ld (LIBREC),a
  ld hl,DoHook
  inc (hl)
  jp firstRun

doGuard:
  ld hl,(DoHook)
  ld a,h
  or l
  ret z
  push hl
  call doAddr
  push de
  call doExit
  pop hl
  ex de,hl
  ld a,1         ; LD BC,start
  rst $28
  ex de,hl
  call ldDew
  pop de
  ld a,$CD
  rst $28
  ret

doHelper:
  ld hl,(DoHook)
  ld a,h
  or l
  ret z
  ld hl,(POS)
  ld (DoHook),hl
  ld a,$2A       ; LD HL,(frame head)
  ld de,RT_CTX+6
  call emitRt
  ld hl,dgCode
  ld b,dgLen
  call emitHb
  ld hl,CsynMsg
  ld b,CSYNLEN
  jp ngenhed

; Position independent code copied
; into the application. At most 36
; FORs fit in the 1024-byte arena.
; Never follow the caller's frames.
; FOR+7 addresses the location word
; just past its CF or D7 opcode.

dgCode:
  ld a,37
  ex af,af'
dgWalk:
  ld a,h
  or l
  ret z
  push hl
  pop ix
  ld a,(hl)
  cp 1
  ret z          ; GOSUB boundary
  ex af,af'
  dec a
  jr z,dgBad
  ex af,af'
  ld l,(ix+7)
  ld h,(ix+8)
  or a
  sbc hl,bc
  jr c,dgNext
  add hl,bc
  or a
  sbc hl,de
  jr c,dgBad
dgNext:
  ld l,(ix+1)
  ld h,(ix+2)
  jr dgWalk
dgBad:
dgLen     EQU   dgBad-dgCode
