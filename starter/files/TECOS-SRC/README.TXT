TECOS ROM SOURCES

This volume holds
all the sources of
the Tecos ROM. Read
them, change them
and build your own.

CD A:TECOS-SRC
puts this volume on
A:. Use TED to edit
and Ctrl-S to save.

TRY IT

The prompt shows
[more] when a list
fills the screen. In
TEXT.ASM on line 20
change [more] to
[MORE]. Keep the
rest of the line.

Quit TED with F10
and type BUILD. It
ends with
Not the ROM in use
because this ROM is
now your own.

Change it back and
BUILD again. It ends
with
Same as this ROM.

BUILD

BUILD makes
TECOS.ROM here. It
takes about
3 minutes.

TECOS.ROM is the
16 KiB image for a
ROM chip mapped at
C000h. Copy it to a
PC to program one.
Nothing on the card
installs it. BUILD
never changes the
ROM in the board.

At the end BUILD
says whether the
image is the same
as the ROM in use.
Unchanged sources
give the ROM this
card shipped with.

CLEAN deletes what
BUILD made.

HOW IT WORKS

PROBE.ASM measures
the workspace below
BF00h. MAKEROM puts
its start address in
WSBASE.ASM.

TECOS.ASM then takes
in ROM.ASM, which
lists the ROM's
parts in order.
MAKEROM cuts out the
ROM's own bytes and
fills the rest with
FFh.

Add a variable to
RAM.ASM and BUILD
moves the workspace
to fit. If the ROM
is over 16 KiB the
build stops and
leaves no TECOS.ROM.

The shell on C: uses
fixed addresses just
below BF00h. If you
move them, change
SHELL.INC on
UTIL-SRC and build
the shell there.

Keep a working ROM
chip before you try
a new one.

SPACE

TAS has room for
about 390 more names
in this build with
one display service
loaded.

WHERE TO START

ROM.ASM lists every
part and says what
it does. Read BOOT
to see Tecos start
and SERVICES to see
the ROM calls. The
font is in FONT.ASM.
Commands such as DIR
are in the shell, on
UTIL-SRC.

SHARING

Tecos is free under
the GNU GPL, version
3 or later. You can
change it and give
it away. Give your
sources with it.

THE FILES

ROM      the parts
LAYOUT   addresses
RAM      variables
ABI      ROM calls
CONFIG   version and
         serial rate
FORMAT   card format
GEOM     drive sizes
FONT     characters
RESET    first bytes
TABLES   constants
TEXT     messages
BOOT     cold start
BIOS     the BIOS
CONSOLE  console
KEYBOARD keys
TERM     terminal
TERMROWS its rows
VIDEO    displays
TMS      VDP probe
VDPOFF   VDP off
LCD      LCD console
SD       card driver
VOL      volumes
VOLSVC   mounting
VOLUTIL  its helpers
CCP      the prompt
CCPLOAD  COM loader
CCPDIR   drive names
CCPCMD   the line
CCPTERM  the pager
BDOS     CP/M calls
BDOSFILE files
BDOSREC  records
BDOSBLK  blocks
BDOSFN   queries
BDOSLOG  login
BDOSALV  free space
BDOSCON  errors
SERVICES ROM calls
CACHE    block cache
HK       late writes
LOADER   services
REGISTRY and their
         records
SVCFILE  .SVC files
END      the end
