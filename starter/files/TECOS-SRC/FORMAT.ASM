; The card format's numbers. Cards made
; elsewhere use the same ones, so a
; change here needs cards to match.

; The header is block 0 of the card. A
; volume's descriptor says where it is.

FMTMAJ    EQU   1     ; format version
HDRSZ     EQU   512   ; header bytes
DSCSZ     EQU   32    ; one descriptor
MAXVOL    EQU   127   ; volumes, 1.1
MAXVOL0   EQU   8     ; volumes, 1.0
DSCBLK0   EQU   15    ; in block 0

; Offsets in the header

HMAJOR    EQU   8     ; major version
HMINOR    EQU   9     ; minor version
HDRIVES   EQU   22    ; drives wanted
HTSUM     EQU   23    ; table checksum
HHDRSZ    EQU   10    ; is HDRSZ
HDSCSZ    EQU   12    ; is DSCSZ
HCOUNT    EQU   14    ; volumes there
HBLOCKS   EQU   16    ; blocks in all
HCKSUM    EQU   20    ; block 0's sum
HDESC     EQU   32    ; descriptors

; Offsets in a descriptor

DVOLID    EQU   0     ; volume number
DSTART    EQU   4     ; first block
DLEN      EQU   8     ; its blocks
DGEOM     EQU   12    ; GEO2M or GEO8M
DFLAGS    EQU   13    ; DFREAD
DMOUNT    EQU   14    ; drive at start
DLABEL    EQU   16    ; its name
DFREAD    EQU   1     ; read-only flag
DUNMNT    EQU   255   ; DMOUNT: none
ALIGNB    EQU   8     ; start multiple

; The two sizes of volume: the number in
; DGEOM, the blocks and the bytes of its
; allocation vector.

GEO8M     EQU   4
LEN8M     EQU   16384
ALV8M     EQU   256
GEO2M     EQU   3
GEOLEN    EQU   4096
ALVSIZ    EQU   64
