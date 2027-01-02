; Symbol image shared by Disk, Debugger
; and Editor. The final 16 bytes are
; outside the checksum. Count the CRC
; in blocks of at most 255 bytes.

%IF Tbug
ValBytes  EQU   2048
StBytes   EQU   256
MapBytes  EQU   2816
CrcRuns   EQU   14
CrcSpan   EQU   200
%ELSE
ValBytes  EQU   3072
StBytes   EQU   512
MapBytes  EQU   4096
CrcRuns   EQU   16
CrcSpan   EQU   255
%ENDIF
