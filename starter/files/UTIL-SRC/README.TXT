UTILITY SOURCES

This volume holds
the sources of the
shell, the utilities
and the services on
C:SYSTEM.

BUILD

BUILD makes all
eleven here in about
4 minutes.

To build one, type
its line from
BUILD.CMD without
the C:, such as

TAS HEX
TAS VOL
TAS GLCD GLCD.SVC

Seconds for each:

SHELL  60  HELP  13
MENU   16  HEX   14
VOL    22  XFER  17
UNZIP  29  ZIP   20
GLCD   15  VDP   15
MON3   29

Unchanged sources
give the programs
on C: exactly.

TRY IT

Type A:VOL for the
new VOL. A program
on this drive runs
before C:'s.

A:SHELL DIR runs one
command in the new
shell. The old one
stays in charge.

INSTALL

INSTALL lists the
builds that differ
from C:'s and asks
first. The files it
replaces stay on C:
as NAME.OLD. Reset
to start new
services.

REVERT swaps each
listed program with
its .OLD file on C:.
Run it again to
swap back.

Each build and each
copy on C: must fit
one directory entry
(32 KiB at most).
INSTALL and REVERT
stop before changing
a larger file.

CLEAN deletes the
builds here. It
leaves C: alone.

IF IT GOES WRONG

INSTALL copies each
build to C: as .NEW
and checks it before
replacing anything.

Rename failed

Some programs may
have changed. Check
the card. If a file
is read-only, make
it writable first.

After this error or
a power cut, run the
same command again.
Keep .OLD and .SWP
files for recovery.

Finish .SWP revert?

Check the names.
Press Enter only if
REVERT was cut short
and you want to swap
these files. If you
do not recognise a
.SWP file, press Esc
and inspect it with
CMDR.

Check the result
first if REVERT may
have finished. A
second REVERT swaps
the programs back.

If SHELL.COM is
missing, the ROM
starts CMDR. If the
shell is faulty,
hold a keypad key
through reset. Type
CMDR at the prompt.

On C: check that
SHELL.OLD is there.
Move a faulty shell
to SHELL.BAD, then
rename SHELL.OLD to
SHELL.COM.

THE FILES

SHELL.ASM  shell
 SHELL*.ASM
 SHELL.INC  ROM data
HELP.ASM   help text
MENU.ASM   F9 menu
HEX.ASM    hex view
VOL.ASM    volumes
 VOL*.ASM
XFER.ASM   XMODEM
 PANEL.ASM transfers
 WIRE.ASM  serial
 RECEIVE.ASM
 SEND.ASM
ZIP.ASM    packer
 PACKDIR.ASM
 PACKFILE.ASM
 PACKOUT.ASM
UNZIP.ASM  unpacker
 ARCHIVE.ASM
 ZIPNAME.ASM
 ZIPDISK.ASM
 INFLATE.ASM
GLCD.ASM   GLCD
VDP.ASM    VDP
MON3.ASM   MON-3
 MON3*.ASM
ABI.INC    ROM calls
SETUP.ASM  installer
 FILES.INC its list
