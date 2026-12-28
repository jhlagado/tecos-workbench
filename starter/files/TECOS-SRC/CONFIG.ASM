; The version and the serial timing.

; The version the startup screen and
; service 0 give: 0.1 is 0 and 1.

VERHI     EQU   0
VERLO     EQU   1
ROMVER    EQU   $0001

; Delay counts for 4800 baud, 8N2, on a
; 4 MHz CPU. CONSOLE.ASM gives the time
; each loop takes. For another rate or
; clock, work all five out again.

TXDLY     EQU   49    ; each bit sent
TXSTOP    EQU   105   ; stop bits sent
RXDLY     EQU   50    ; each bit read
RXHALF    EQU   70    ; to mid bit
RXPOLL    EQU   77    ; wait for start
