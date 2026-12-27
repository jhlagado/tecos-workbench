; One disk file, for the editor and for
; BASIC. The words FcbAt, ExtAt and
; RecAt at the start of the part in use
; give its control block, the extension
; there and its record. The jumps ioCall
; and ioError there are its call of the
; BDOS and its error exit.

%include "IONAME.ASM"
%include "IORECORD.ASM"
%include "IOABORT.ASM"

Backup:   DB    "~B2"
Temp:     DB    "~B1"
