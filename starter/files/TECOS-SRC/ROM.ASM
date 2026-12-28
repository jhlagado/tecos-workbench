; Tecos ROM image, C000h-FFFFh: the
; reset jump, the table, one block of
; read-only data and one block of code,
; with the free space at the end.
; Include order is assembly order.

; Names and numbers. These make no
; bytes: the ROM calls, the workspace
; address, the version, the card format,
; and then the RAM layout and variables.

%INCLUDE "abi.inc"
%INCLUDE "gen/wsbase.asm"
%INCLUDE "gen/config.asm"
%INCLUDE "gen/format.asm"
%INCLUDE "layout.asm"
%INCLUDE "ram.asm"

; The start of the ROM. RESET jumps to
; the cold boot. ABI is the entry at
; C003h that programs check.

%INCLUDE "reset.asm"
%INCLUDE "abi.asm"

; Data that never changes: tables, disk
; sizes, the font and messages.

%INCLUDE "tables.asm"
%INCLUDE "gen/geom.asm"
%INCLUDE "gen/font.asm"
%INCLUDE "text.asm"

; Starting up, then the CP/M BIOS that
; the BDOS calls for every device.

%INCLUDE "boot.asm"
%INCLUDE "bios.asm"

; The console: serial, the matrix
; keyboard and the terminal that the
; displays share. TMS and VDPOFF look
; after the VDP, LCD the 20 x 4 display.

%INCLUDE "console.asm"
%INCLUDE "keyboard.asm"
%INCLUDE "term.asm"
%INCLUDE "termrows.asm"
%INCLUDE "video.asm"
%INCLUDE "tms.asm"
%INCLUDE "vdpoff.asm"
%INCLUDE "lcd.asm"

; The card: SD reads and writes, then
; finding and mounting its volumes.

%INCLUDE "sd.asm"
%INCLUDE "vol.asm"
%INCLUDE "volsvc.asm"
%INCLUDE "volutil.asm"

; The prompt. It reads a line and loads
; SHELL.COM or a program. The commands
; such as DIR are in SHELL, on UTIL-SRC.

%INCLUDE "cpm/ccp.asm"
%INCLUDE "cpm/ccpload.asm"
%INCLUDE "cpm/ccpdir.asm"
%INCLUDE "cpm/ccpcmd.asm"
%INCLUDE "cpm/ccpterm.asm"

; The BDOS: the CP/M calls through 0005h
; for the console, files and records.

%INCLUDE "cpm/bdos.asm"
%INCLUDE "cpm/bdosfile.asm"
%INCLUDE "cpm/bdosrec.asm"
%INCLUDE "cpm/bdosblk.asm"
%INCLUDE "cpm/bdosfn.asm"
%INCLUDE "cpm/bdoslog.asm"
%INCLUDE "cpm/bdosalv.asm"
%INCLUDE "cpm/bdoscon.asm"

; The numbered ROM calls for the TEC-1G
; hardware.

%INCLUDE "services.asm"

; The block cache and the housekeeping
; that writes changed blocks later.

%INCLUDE "cache.asm"
%INCLUDE "hk.asm"

; Loading .SVC services at the top of
; memory, and the end of the code.

%INCLUDE "loader.asm"
%INCLUDE "registry.asm"
%INCLUDE "svcfile.asm"
%INCLUDE "end.asm"
