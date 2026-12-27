TAS SOURCES

CD A:TAS-SRC
puts this volume on
A:. Use TED to edit
the source and save
with Ctrl-S.

TAS assembles Z80
source. Start with
TAS.ASM.

In MSG.ASM on line
115 change usage to
USAGE. Keep the rest
of the line.

BUILD

Quit TED with F10.
Type BUILD. Wait for
the prompt and check
for errors. A failed
build can leave an
older TAS.COM here.

Type A:TAS with no
arguments. Look for
USAGE in the error
message.

INSTALL

Type INSTALL. Check
the name and press
Enter to replace
C:TAS.COM or Esc
to cancel. The old
copy stays on C: as
TAS.OLD.

Reset, then type
CD A:TAS-SRC
and try it again
with C: in place of
A: on the command.

REVERT

Type REVERT and
press Enter to swap
the copies on C:.
Try the C: command
again to check the
original.

If the new TAS fails
to build SETUP, type
SETUP /R here before
you run CLEAN.

After a power cut or
Rename failed, keep
.OLD and .SWP. Check
the card. Repeat the
command if it did
not finish. Confirm
a .SWP swap only for
a REVERT you began.
If REVERT finished,
another swaps back.

CLEAN

Type CLEAN to remove
the local build and
SETUP files. Your
edited source stays.
