.tfold:
  ld a,(RGW+6)   ; the operation
  ld hl,(RGW+4)  ; the right one
  ex de,hl       ; HL = left, DE = right
  call rgArith   ; fold them
  jr c,.tno      ; not a word
  ex de,hl       ; DE = the result
  ld bc,3*256+1  ; three out, one in
  jr .put1       ; write it

; C + drops a zero, else merges.

.tadd:
  ld a,d         ; C is zero?
  or e           ; + 0?
  jr z,.tdrop
  ld a,RG_ADD    ; merge additions

; C op C op is one C op for + and *,
; and for \, whose divisors multiply,
; when the result is a word. A is op.

.tmrg:
  ld hl,RGW+9    ; the fourth step
  cp (hl)        ; the same op again?
  jr nz,.tno
  ld b,a         ; the operation
  ld a,(RGW+6)   ; the third step
  cp RG_CONST    ; after a constant?
  jr nz,.tno
  ld hl,(RGW+7)  ; the second one
  ld a,b         ; the operation
  cp RG_IDIV     ; a quotient?
  jr nz,.tmg2
  bit 7,h        ; a positive divisor?
  jr nz,.tno     ; negative
  ld a,h         ; zero?
  or l
  jr z,.tno      ; zero divisor
  ld a,RG_MUL    ; divisors multiply

.tmg2:
  push bc        ; kept
  call rgArith   ; HL = the merged one
  pop bc         ; back
  jp c,.tno      ; past a word
  ex de,hl       ; DE = the result
  ld a,b         ; the operation
  ld (RGNEW+3),a    ; its operation
  ld bc,4*256+2  ; four out, two in
  jr .put1       ; write them

; C - drops a zero, else is -C +.

.tsub:
  ld a,d         ; C is zero?
  or e           ; - 0?
  jp z,.tdrop
  call rgNegW    ; DE = -C
  jp c,.tno      ; -32768
  ld a,RG_ADD    ; becomes +
  ld (RGNEW+3),a    ; the second record
  ld bc,2*256+2  ; two out, two in
  jr .put1       ; write them

; C * drops a one, makes -1 a negation
; and else merges.

.tmul:
  ld a,d         ; the high byte
  or a           ; zero?
  jr nz,.tmn     ; not one
  ld a,e         ; the low byte
  dec a          ; * 1?
  jp z,.tdrop    ; drop * 1

.tmn:
  ld a,d         ; FFFFh when -1
  and e
  inc a          ; * -1?
  ld a,RG_MUL    ; else merge
  jr nz,.tmrg
  ld a,RG_NEG    ; a negation
  ld (RGNEW),a   ; its record
  ld bc,2*256+1  ; a negation
  jp rgSplice    ; replace them

; C \ merges when C is positive.

.tdiv:
  bit 7,d        ; negative?
  jp nz,.tno
  ld a,d         ; zero?
  or e
  jp z,.tno
  ld a,RG_IDIV   ; merge quotients
  jr .tmrg       ; as for + and *

; HL = HL op DE for record operation
; A, + - * or \ by a power of two.
; Carry when the result is not a word,
; or for any other operation. Main
; registers change.

rgArith:
  cp RG_ADD      ; +?
  jr z,.aadd
  cp RG_SUB      ; -?
  jr z,.asub
  cp RG_MUL      ; *?
  jr z,.amul
  cp RG_IDIV
  scf            ; nothing else folds
  ret nz
  call rgLog2    ; B = its power
  ret c          ; not a power
  jp rgTrunc     ; HL \ 2^B

.aadd:
  or a           ; no carry in
  adc hl,de      ; sets overflow
  jr .aov        ; check it

.asub:
  or a           ; no borrow in
  sbc hl,de      ; sets overflow

.aov:
  scf            ; past a word
  ret pe         ; past a word
  ccf            ; a word
  ret

.amul:
  push de        ; the right
  ex de,hl       ; DE = the left
  ld hl,RGT      ; as 32 bits
  call rgExt     ; RGT = the left
  pop de         ; the right
  ld hl,RGT      ; the product
  call rgMul4    ; times the right
  ret c          ; past 24 bits
  ld hl,RGT      ; the product
  call rgFitW    ; a word?
  scf            ; not a word
  ret nz
  ld hl,(RGT)    ; the product
  or a           ; carry clear
  ret

; Replace B records at RGPOS with C
; from RGNEW, C no more than B. Return
; carry: the records changed. Main
; registers change.

rgSplice:
  push bc        ; the counts
  ld a,(RGPOS)   ; the position
  add a,c        ; where the tail goes
  call rgRec     ; HL at it
  ex de,hl       ; DE: the target
  pop bc         ; the counts
  push bc        ; kept
  ld a,(RGPOS)   ; the position
  add a,b        ; the tail's first
  ld c,a         ; the tail's index
  call rgRec     ; HL at the tail
  ld a,(RGCOUNT)    ; the count
  sub c          ; records in the tail
  ld c,a         ; records
  add a,a        ; twice
  add a,c        ; their bytes
  jr z,.spnew    ; no tail
  ld c,a         ; bytes
  ld b,0         ; high byte zero
  ldir           ; the tail moves down

.spnew:
  pop bc         ; the counts
  ld a,(RGCOUNT)    ; the count
  sub b          ; less those out
  add a,c        ; plus those in
  ld (RGCOUNT),a    ; the new count
  ld a,c         ; the new records
  or a           ; new records?
  jr z,.spdone   ; none
  ld b,a         ; records
  add a,a        ; twice
  add a,b        ; their bytes
  ld c,a         ; bytes
  ld b,0         ; high byte zero
  ld a,(RGPOS)   ; the position
  call rgRec     ; HL at it
  ex de,hl       ; DE: the target
  ld hl,RGNEW    ; the new records
  ldir           ; put them in

.spdone:
  scf            ; changed
  ret

; Move a constant left operand of +, *,
; AND, OR or XOR after its right one,
; a value with no effects, unless that
; ends in a constant, and a load after
; one that is computed. Carry when one
; moved. Main registers change.

rgReord:
  call rgStarts  ; where steps start
  ld c,0         ; the step

.rolp:
  ld a,(RGCOUNT)    ; the count
  cp c           ; all done?
  jr z,.rono     ; nothing moved
  ld a,c         ; this step
  call rgRec     ; its record
  ld a,(hl)      ; its operation
  cp RG_ADD      ; +?
  jr z,.rochk
  cp RG_MUL      ; *?
  jr z,.rochk
  cp RG_AND      ; AND, OR, XOR?
  jr c,.ronx     ; not those
  cp RG_XOR+1    ; past XOR?
  jr nc,.ronx    ; none

.rochk:
  ld a,c         ; this step
  dec a          ; the step before
  call rgStA     ; the right one's start
  or a           ; at the start?
  jr z,.ronx     ; no left one
  dec a          ; the left one's end
  ld e,a         ; kept
  call rgStA     ; its start
  cp e           ; a single record?
  jr nz,.ronx    ; not one record
  ld a,e         ; the left one
  call rgOp      ; its operation
  cp RG_CONST    ; a constant?
  jr z,.rocn     ; yes
  ld a,e         ; a load: the right
  add a,2        ; one record?
  cp c           ; a leaf?
  jr z,.ronx     ; then it stays
  jr .rorot      ; else it moves

.rocn:
  ld a,c         ; this step
  dec a          ; the step before
  call rgOp      ; its operation
  cp RG_CONST    ; the right one ends
  jr z,.ronx     ; in a constant

; Swap the constant forward, one record
; at a time, to just before the step.

.rorot:
  ld a,e         ; the constant's
  push bc        ; kept
  push de        ; kept
  call rgSwap    ; one place on
  pop de         ; back
  pop bc         ; back
  inc e          ; it moved
  ld a,e         ; its place
  inc a          ; and the next
  cp c           ; before the step?
  jr c,.rorot
  scf            ; changed
  ret

.ronx:
  inc c          ; the next step
  jr .rolp       ; and on

.rono:
  or a           ; nothing moved
  ret

; Records A and A + 1 change places.
; Main registers change.

rgSwap:
  call rgRec     ; HL at it
  ld d,h         ; DE = HL
  ld e,l
  inc de         ; the next
  inc de         ; record
  inc de         ; the next one
  ld b,3         ; its bytes

.swlp:
  ld a,(de)      ; the next's byte
  ld c,(hl)      ; this one's
  ld (hl),a      ; swap a byte
  ld a,c         ; this one's
  ld (de),a      ; goes on
  inc hl         ; the next byte
  inc de         ; of each
  djnz .swlp
  ret

; DE = -DE, carry when DE was -32768,
; whose negation is not a word. A
; changes.

rgNegW:
  xor a          ; zero
  sub e          ; 0 - E
  ld e,a         ; the low byte
  sbc a,a        ; the borrow
  sub d          ; 0 - D - borrow
  ld d,a         ; negated
  xor $80        ; 8000h?
  or e           ; 8000h?
  ret nz         ; carry clear
  scf            ; -32768
  ret

; B = k when DE is 2^k, 1 to 16384.
; Otherwise carry. A changes.

rgLog2:
  ld a,d         ; the high byte
  or e           ; zero?
  scf            ; carry: no power
  ret z          ; zero
  bit 7,d        ; the sign
  scf            ; carry: negative
  ret nz         ; negative
  push de        ; kept
  ld b,0         ; the count

.l2lp:
  srl d          ; halve it
  rr e           ; a bit out
  jr c,.l2bit    ; the lowest one
  inc b          ; one more
  jr .l2lp       ; and on

.l2bit:
  ld a,d         ; the rest
  or e           ; any other?
  pop de         ; back
  scf            ; more bits
  ret nz
  ccf            ; a power of two
  ret

; HL = HL \ 2^B, truncated toward zero
; as \ does: a negative HL first gains
; 2^B - 1. Carry clear. AF and B
; change.

rgTrunc:
  or a           ; carry clear
  inc b          ; test B
  dec b          ; by 1?
  ret z          ; B is 0
  bit 7,h        ; negative?
  jr z,.trsh     ; not negative
  push de        ; kept
  push bc        ; B kept
  ld de,1        ; one

.trb:
  sla e          ; doubled
  rl d           ; DE = 2^B
  djnz .trb      ; B times
  pop bc         ; back
  dec de         ; 2^B - 1
  add hl,de      ; the bias
  pop de         ; back

.trsh:
  sra h          ; halved
  rr l           ; the low byte
  djnz .trsh     ; B times
  or a           ; carry clear
  ret
