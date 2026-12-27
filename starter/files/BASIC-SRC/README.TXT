Building BASIC

BUILD makes all three files here.
INTERP builds BASE.COM on its own.
RUNTIME builds BASEC.RTL and writes
the includes needed by COMPILE.
COMPILE builds BASEC.COM. Run it after
each RUNTIME, or on its own after
editing just the compiler.

Use a writable volume. The scripts
erase old results before rebuilding.
Press Enter at each DEL prompt.
No matches is normal on the first
build. Check for assembly and
packing errors.
The shell may run later commands
after an error. Correct it and run
the script again before using output.

To try a visible change, edit DATA.ASM.
Change Usage: to Build: in UseMsg.
Save, then type

COMPILE
A:BASEC

The new message should appear. Keep
all three files on this drive.
The compiler opens the library beside
itself. No step installs on SYSTEM.

The compiler

BASEC.ASM includes the compiler parts
in order. WORK.ASM gives the workspace
starting at BSSBASE just past the code.
MAP measures this in the first pass.
KEYWORDS.INC holds the spelling lists.
RTL.INC names runtime entries and gives
each module's offset, total length and
code length in bytes.

The runtime

CONSOLE includes the error handler,
break polling and file routines.
INPUTNUM and INPUTSTR share INPUT.
MAP writes CUR.INC to select a module.
HERE and MOVED assemble the same code
twice. Each group of addresses moves
by its own multiple of 0101h. MAP
writes each module's exports and size
to an include with the same name.

PACKRTL compares each pair of images.
It finds the address words that move
and writes their relocation lists.
The module sources name the patches
needed for file I/O. RTCOPY.INC gives
the order. PACKRTL measures each span,
writes RTL.INC and stamps the library
and directory with the same checksum.

The editor and interpreter

BASECORE holds shared code and state.
BASERUN and BASEEDIT load at the same
address. BOOT starts in the editor's
work area. PACKBASE joins the four
parts on disk with zeroes in the gaps.

MAP turns each probe's export table
into the include file for the next
part. BIND.INC calculates the layout
from those measurements. PACKBASE
checks each size and stamps the three
reloadable parts with one checksum.

Both scanners include KEYWORDS.INC.
The editor uses byte offsets and the
compiler uses absolute addresses.

To fit the 2 MiB volume the packers
erase each temporary BIN after reading
it. To inspect one runtime module,
run RUNTIME first, then for example

MAP STRINGS CUR.INC
C:TAS HERE STRINGS.BIN

Run RUNTIME again to regenerate the
includes before compiling.
