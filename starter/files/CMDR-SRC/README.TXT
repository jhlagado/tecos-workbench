CMDR SOURCES

CD A:CMDR-SRC
puts this volume on
A:. Use TED to edit
the source and save
with Ctrl-S.

Commander has two
file panels and a
small editor. Its
sources start in
CMDR.ASM.

In CMDRHELP.ASM on
line 39 change
F1 Help to F1 HELP.
Keep the rest of the
line.

BUILD

Quit TED with F10.
Type BUILD. Wait for
the prompt and check
for errors. A failed
build can leave an
older CMDR.COM or
CMDRHELP.HLP here.

Run A:CMDR. Press F1
to see F1 HELP. Esc
returns to the files
and F10 quits.

INSTALL

Type INSTALL. Check
the name and press
Enter to replace
C:CMDRHELP.HLP or
Esc to cancel. The
old copy stays on C:
as CMDRHELP.OLD. A
changed CMDR.COM is
listed there too.

Reset, then type
CD A:CMDR-SRC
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