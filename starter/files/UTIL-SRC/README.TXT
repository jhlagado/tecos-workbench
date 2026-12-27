UTILITY SOURCES

This volume holds
the sources of the
shell, the utilities
and the services on
C:SYSTEM.

BUILD

BUILD makes all
eight here. It takes
about 3 minutes.

To build one, type
its line from
BUILD.CMD without
the C:, such as

TAS VOL
TAS GLCD GLCD.SVC

Seconds for each:

SHELL  40  HELP   9
VOL    20  XFER  16
UNZIP  28  GLCD  14
VDP    13  MON3  28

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

REVERT swaps every
.OLD file on C: with
its program. Run it
again to swap back.

CLEAN deletes the
builds here. It
leaves C: alone.

IF IT GOES WRONG

INSTALL copies and
checks every file as
NAME.NEW first. If
that fails, nothing
has changed.

If the power fails
while names change,
a program may be
missing. Rename its
.OLD file with CMDR.
The ROM starts CMDR
if SHELL.COM is
missing.

If the new shell is
faulty, hold a key
through reset. Then
type CMDR. Delete
SHELL.COM and rename
SHELL.OLD on C:.

THE FILES

SHELL.ASM  shell
 SHELL*.ASM
 SHELL.INC  ROM data
HELP.ASM   help text
VOL.ASM    volumes
 VOL*.ASM
XFER.ASM   XMODEM
 WIRE.ASM  serial
 RECEIVE.ASM
 SEND.ASM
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