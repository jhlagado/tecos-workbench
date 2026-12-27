; Each part has its own load address.
; Run and Edit share one and start on
; sector boundaries in the file. Boot
; follows Edit with no gap.

  ORG $100
  jp pack
%include "PACKIO.INC"
%include "CRC.INC"
PassNo    EQU   0
Part      EQU   0
%include "BIND.INC"
Length    EQU   EditRec*128+EditLen
Records   EQU   (Length+127)>>7
%IF (Records*128) >> 15
  tooBig
%ENDIF

Output:   DB    "BASIC   COM"

pack:
  ld hl,Image
  ld (hl),0
  ld de,Image+1
  ld bc,Records*128-1
  ldir           ; clear record gaps

  call load
  DB "BASECOREBIN"
  DW Image,RunOrg-$100

  call load
  DB "BASERUN BIN"
  DW Image+RunRec*128,RunLen

  call load
  DB "BASEEDITBIN"
  DW Image+EditRec*128,SwapLen

  call load
  DB "BOOT    BIN"
  DW Image+EditRec*128+SwapLen,EditLen-SwapLen
; CRC over the packed file with the
; three stamp fields still zero. Keep
; the original edition compatible by
; applying the change from its CRC.

  ld hl,Image
  ld bc,Length
  call crc
  ld hl,Sign
  ld de,Mask
  ld b,4
stamp:
  ld a,(de)
  xor (hl)
  ld (hl),a
  inc hl
  inc de
  djnz stamp
  ld de,Image+MarkAt
  call mark
  ld de,Image+RunRec*128
  call mark
  ld de,Image+EditRec*128
  call mark
  ld hl,Output
  ld bc,Records      ; records in BASIC.COM
  jp save


mark:
  ld hl,Sign
  ld bc,4
  ldir
  ret

; Original CRC XOR original stamp.

Mask:     DW    $BB9E^$8B13
          DW    $3F09^$D09B
