; CMDR's command line row and launch
; texts, included by cmdr.asm after
; run.asm.

; Leave DE after the prompt. Keep B
; for the key passed to TN_EDIT.

runPrm:
  call clrScr
  call runDrv
  ld a,'>'
  jp putA

runScr:
  call runPrm ; idle prompt

runSend:
  ld bc,(Size)
  dec b
  ld a,c
  cp 32
  jr c,.row
  dec b          ; above the key bar

.row:
  jp edSend

ComTx:    DB    "COM"
SvcTx:    DB    "SVC"
Mn3Tx:    DB    "MN3"
CmdTx:    DB    "CMD"
ExtName:  DB    "CMDR    EXT"
MnuName:  DB    "CMDR    MNU"
HlpName:  DB    "CMDRHELPHLP"
BackTx    EQU   ExtName
HexTx:    DB    "HEX",SPACE+80h
TedTx:    DB    "TED",SPACE+80h
BasicTx:  DB    "BASIC",SPACE+80h
