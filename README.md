# Tecos Workbench

A web application for building and managing the TEC-1G's SD cards and their
files, with the TEC-1G running Tecos as one of its pages. Everything runs in the
browser: the cards are kept in the browser's own storage, and nothing is sent
anywhere.

Open [Cards](https://workbench.tec-os.org/#/) to download the supplied 16 KiB
Tecos ROM as `tecos.bin` or Intel HEX (`tecos.hex`), or save `starter.img`.
These downloads leave your cards alone. **Card → Download Tecos ROM (.bin)** also
saves `tecos.bin`. For the assembly source, make a
starter card and open its TECOS-SRC volume. Read README.TXT there before
running `BUILD` to make TECOS.ROM.

At the prompt, choose **Load ROM…** in the emulator. Boot TECOS.ROM from
TECOS-SRC or choose a 16 KiB Tecos `.bin` or `.rom` file on your computer.
Workbench saves the card and starts a copy with the new ROM. The copy stays
in Cards. Reset and Power cycle keep the ROM. Select the ROM name to restart
the copy with the supplied ROM. Changing cards or reloading also restores it.

To see the first edit in README.TXT, type `CON TTY`, then type
`TYPE C:HELP.TXT` in the serial terminal. Look for `[MORE]` at the first
pause. Only the serial terminal prints this message.

Use a compatible Tecos build. Workbench checks the size, reset jump and
signature. Its keyboard and display helpers still use the supplied symbol
map. If you move those routines or their data, the controls may stop working.
While a local ROM runs, change files from Tecos itself.

It has three pages:

- **Cards**, the front page: the card library. Create starter card, New blank
  card, Import image and Duplicate add cards; Export image saves one to disk as
  `NAME.img`. A blank card has empty WORK (A:, 2 MiB), STORE (B:, 2 MiB)
  and SYSTEM (C:, 8 MiB) volumes. The browser keeps the last three versions
  of each card.
- **Card**: one card's volumes and files. Upload adds files to the volume
  shown, Download takes them off, and Delete removes them. The Copy as control
  says whether a file goes as CP/M text or as it is.
- **Emulator**: the TEC-1G running a card from the library, with its LCD,
  both its displays, the GLCD and the VDP, and its front panel and serial
  terminal. It keeps running while another page is shown.

The Workbench is at [workbench.tec-os.org](https://workbench.tec-os.org/). The
Tecos Viewer, the page the Workbench started from, stays at
[jhlagado.github.io/tecos-viewer](https://jhlagado.github.io/tecos-viewer/),
with its standalone single page and its Preview. A card kept in the Viewer
stays there, as browsers keep each site's storage apart: export it from the
Viewer and import it here. [app/README.md](app/README.md) describes the
application's code and [Reading the Workbench](docs/reading.md) follows it
through its files.

## The TEC-1G

The machine has one keyboard, as the TEC-1G has one matrix: while the machine
has focus, keys go to the matrix keyboard whichever display was clicked, and a
chip on the Emulator page says where keys go. The serial terminal and the phone
keyboard keep their own. Page Up, Page Down, Home and End reach the machine as
Fn with an arrow (on a Mac those keys are fn with an arrow already), which Tecos
sends as `ESC [ 5 ~`, `ESC [ 6 ~`, `ESC [ H` and `ESC [ F`; Shift with an arrow
is `ESC [ 1 ; 2` and the arrow's letter, and Shift with Tab is back-tab,
`ESC [ Z`. Option (Alt) with a letter is Ctrl with it, for the Ctrl keys macOS
keeps for itself. On the matrix, Ctrl with a letter is that letter's key held
with Ctrl, as on the board, so `^C` breaks and TED's `^C` copies.

On a phone, tap the display to bring up the keyboard. The keypad below
the display includes F1 to F10 and the navigation keys. Tap Ctrl or Shift
then the next key, for example Ctrl then Enter or Shift then Tab. Tap the
highlighted modifier again to cancel it.

Type `CMDR` at the LCD prompt to open Commander. Open **Commander
keys** below the LCD to use its labelled function keys with a mouse or
touch screen. **Command** sends Ctrl+Enter and **Mark** sends Space.
The keys go to the TEC-1G matrix. Ctrl+F5 opens the destination field
with the current name. Shift+F5 opens it blank. On the phone keypad,
tap Ctrl or Shift, then F5. Plain F5 copies under the existing name.

The emulated board has the 20 by 4 LCD and both displays, the GLCD and the
VDP, each in a pane of its own. The LCD heads the right column, above the
front panel and serial. The GLCD and the VDP share the left column, the one
used last on top. `CON LCD`, `CON GLCD` and `CON VDP` at the prompt move the
console, and the display it moves to opens its pane and comes to the top.
`CON GLCD` and `CON VDP` load their display service from SYSTEM when it isn't
loaded. The next power-on starts where the console last was, and the page sets
the display line in the card's `STARTUP.CMD` to match. A first visit starts on
the LCD. The GLCD has a pale blue-grey look of the emulator's own (the board's
is yellow-green), and its dots change slowly, as an LCD's do, so text fades in
and leaves a brief ghost as it scrolls.

The VDP starts at 40 columns. `CON VDP 32`, `CON VDP 40` and `CON VDP 80` set
its width, and the next power-on keeps it.

The Tecos ROM runs `STARTUP.CMD`, scripts and command chains.
On a new starter, `SHELL.COM` provides the prompt and file commands.
Type `HELP` to browse topics or `HELP CD` to look up a command.
Try `DIR` or `DIR /W` to list files. Programs can use the shell's memory
while they run. When they finish, Tecos reloads the shell. Type `EXIT`
for the recovery prompt and `SHELL.COM` to restart the shell.

New cards start on A:WORK with B:STORE as a second empty volume.
C:SYSTEM holds the shell, display drivers, TAS, TED, CMDR, LIVE, LIVEX,
BASIC and BASC. Tecos looks there for commands, so leave C: mounted.
Use `CD` to list volumes and `CD A:WORK` to return to WORK.
Saved cards keep their mounts and files. On older cards with A:SYSTEM,
use B: for other volumes and run `LIVE HELLO` on A:SYSTEM.

For the LIVE example on a new card, type `CD A:ASM` then `LIVE HELLO`.
Press E to edit and Esc to return to Debug. S saves HELLO.COM and
HELLO.TBG. Keep them together when you move a project. Q quits.

CMDR-SRC, TED-SRC, TAS-SRC, BASIC-SRC, UTIL-SRC, LIVE-SRC and TECOS-SRC hold
the project sources. Try `CD A:CMDR-SRC` then `DIR`. Create a new
starter card to get the current sources without overwriting your edits.

On ASM, `TAS SAMPLE` and `SAMPLE` build and run a first
program. After `CD A:ASM`, `TAS DEMO` then `DEMO` build and run the
hardware demo, and `TED DEMO.ASM` reads it. `TAS LIFE` then `LIFE` runs
the Game of Life in assembly. An `.MN3` file is a MON-3 program, which runs by
its name from any drive once `MON3.SVC` is loaded. `TAS SNAKE9 SNAKE9.MN3`
then `SNAKE9` plays Tutankhamen's Snake on the 8 × 8 LEDs, and
`TAS HELLO3 HELLO3.MN3` then `HELLO3` runs the MON-3 LCD example. The service
is in Tecos, under `services/mon3`.

After `CD A:BASIC`, `BASIC TIMES` opens the first BASIC program in the
editor. F5 runs it, and F9 saves and compiles it and returns to
the editor. From the shell, `BASC TIMES` and `TIMES` build and run it,
and `BASC BOUNCE` and `BOUNCE` build a sprite game on the VDP: tap W, A,
S and D or the arrow keys to steer, Q to quit.

## BASIC Caverns

Select the VDP at **80 columns**, type `CD A:BASIC`, then `BASC CAVERNS` to compile the supplied
source, then `CAVERNS` to play. The 35,328-byte executable is created on your
BASIC volume. `TYPE CAVERNS.TXT` gives instructions and
`TED CAVERNS.BAS` opens the author-refined BASIC source. The BASC
compiler and its runtime are on the card.
The game includes the runtime routines it uses.
QUIT followed by N returns to the shell. Returning home banks treasures and
shows the score while permitting more exploration. Developer checkpoints are
separate from the distributed game. There is no in-game SAVE command.
The listing uses ten-step line numbers, uppercase keywords and lowercase
variables, leaving room for reader experiments. The assembly Caverns80
comparison remains development-only.

The firmware tests include a complete quest, a 54-room tour and the exact TED
copy/edit/save/build/run/reopen exercise; these are emulator results.
Physical-board and author gameplay review remain separate.

## Personal cards

Powering on a saved or imported card keeps your installed programs and
services, including your own build of TED.COM. Files you removed stay
removed. Workbench adjusts the display line in STARTUP.CMD and preserves
your shell choice.

Create a new starter card to try the current release alongside your own
card. The emulator creates a starter card when you first open it with
an empty library. Opening Cards directly leaves the library empty.
**Create starter card** saves a copy in the browser and runs it.
**Download starter image (.img)** saves the same release as a file
without adding a card. Use **Export image** to keep your own changes.

The name starts with the release number, for example **Starter 205**.
**Based on Starter 205** stays with the card and its copies after edits
and renaming. **Latest** means the original release is current. Your
files may have changed. Older cards with no recorded revision keep
their names and show no revision.

Workbench checks for updates when you return to the tab and every five
minutes. To refresh, save your work in Tecos, power off the emulator
and choose **Refresh Workbench**. You can keep working until then.

## Running a card

Starting a card in the emulator saves it as a new version, and what Tecos
writes is saved into that version every few seconds, so the version from
before the run is kept. While a card is in the emulator it can't be deleted.
Files added or deleted on its Card page go on the card only while Tecos waits
at its prompt: the change is saved, then the machine resets, as a reset clears
Tecos's block cache. Change card powers off, puts the other card in and powers
on, as on the board. A card whose changes can't be saved stays in, running,
and the page asks what to do: Export image saves the card as it is to a
file, Keep it in leaves it running until a save succeeds, and Discard unsaved
changes lets it go without the changes since its last save, which are lost.

## Saving

The Emulator page reports two separate facts:

- **Guest cache** reports a pending-block count at validated firmware
  boundaries. "Last check" describes an earlier observation; "unavailable"
  means the emulator cannot validate this firmware or memory state. A zero
  count does not prove that an application closed its file.
- **Browser storage** shows pending, saving, saved or failed. "Saved in this
  browser" follows a completed IndexedDB transaction for the current card
  bytes. It can appear alongside pending guest data.

The card image is the current emulated SD contents. File browsing, Download and
Export image read these bytes, excluding pending guest RAM and an
application's unclosed buffers or directory information. Saving is attempted
every two seconds; this is a retry opportunity, not a completion deadline. A
failed save leaves the card in memory and keeps its failure visible while
retrying. Browser storage can fail or be cleared, so export the cards you
want to keep.

Tecos separately holds pending writes in the machine's memory. OS calls
prioritise that work, combining changes to the same block while queued.
Required input tries to drain pending writes before waiting. Failed
acknowledged data writes stay pending and are reported for retry. A rejected
directory update is not published; a prompt alone cannot certify a failed
flush. Housekeeping is cooperative: it cannot run while a program keeps the
CPU without calling the OS. It does not complete an application's unclosed
file or promise crash-proof storage. The emulator never advances a paused
guest to inspect or flush it.

If disk state cannot be rebuilt, `Disk reset failed` / `Enter retries` waits
for Enter before normal commands resume. Reset, Power cycle, Change card and a
change to the running card's files restart the machine and discard writes
still in its RAM cache and unclosed application work. Check and resolve disk
errors before restarting.

## Building and testing


Tecos is a submodule at `tec-os/`, and its commit there is the pin. The
Workbench owns the [TEC-1G machine](src/machine/README.md) and imports
the card and recipe libraries from Tecos. `pins.json` holds the SHA-256 of the ROM, of each file on the
card, with a source volume's under the volume's name as in `TED/ABI.INC`, and
of the starter recipe's canonical form, as Tecos's build at the pin gives
them. The application's own dependencies are in `app/`; the tests take
esbuild and Playwright from `tec-os/node_modules`, which
`npm run tecos` installs.

The build needs the pinned Tecos submodule and the inputs recorded in
`tec-os/test/inputs.json`. The card's programs, LIVE among them, are built
from their sources in Tecos. Supply local inputs in `tec-os/.inputs/`
if a repository is unavailable.

```
git clone --recurse-submodules https://github.com/jhlagado/tecos-workbench.git
cd tecos-workbench
npm run tecos
npm --prefix app install
npm run dev
```

`npm run dev` serves the application with Vite, at the address it prints.

Tecos builds its ROM, card files and services with TAS, run on the host from TAS's runner. `npm run tecos` takes the
runner from `TECOS_TAS_HOST` when set, else `tec-os/.inputs/tas-host`; when neither is there it clones TAS at the runner commit Tecos pins into `tec-os/.inputs/tas-host` and installs its dependencies, as
Tecos's README describes, and Tecos checks the runner against its pins.

- `npm run tecos` builds Tecos's ROM and media in the submodule and stops, naming the cause, if the submodule has changes or what
  it made differs from `pins.json`. That includes the ROM, the card's files and the starter recipe, which is pinned in full by its
  canonical digest. It runs Tecos's `npm run inputs` first, which takes the inputs Tecos's `test/inputs.json` pins,
  each from its variable there when set, else `tec-os/.inputs/`, else a pinned sibling checkout
  beside `tec-os/`, as Tecos's README says, else fetches it, and refuses any that differs from its pin. To supply the files
  without fetching them, put them in `tec-os/.inputs/` or name them in those variables.
- `npm run build` builds the application into `app/dist/`. It stops, naming
  the cause, if Tecos's files don't match `pins.json` or the guest profile
  doesn't match the ROM. It places the ROM, its symbols, the starter recipe and
  the card's files beside the page, puts the build label and the Compact font's
  notices in the page's footer, and writes `app/dist/build.json` last, naming
  both commits, whether each tree was clean and every file's hash.
- `npm run preview` serves that build; `npm run check` drives it in Chromium.
- After moving the `tec-os` pin, `node tools/guest-profile.mjs --rebind` binds `src/guest-profile.json` to the new ROM. It prints
  each changed byte of the observed code; commit the result only when every change is an address operand.
- `npm test` builds the application and runs every test against it;
  `npm run quick` runs the bundle and the serial board's boot, in seconds. Both
  need `npm run tecos` and the application's `npm install` first.

Browser tests normally use Playwright's installed Chromium. Where browser
downloads are unavailable, `TEST_CHROMIUM=/usr/bin/chromium npm test` selects
an installed real Chromium explicitly. Record its version with the test result;
this is not qualification of Playwright's separately distributed browser build.

`npm test` builds the page once, runs one file at a time and has five
minutes. A new test names a fault in the Workbench that no other test
catches, and a slow one replaces another.

Browser save scenarios have individual entry files so each scenario has its
own process lifetime. Shared helpers register no tests. Save setup reuses its
seed tab for a fresh application document after the native storage
transaction completes.

## Publishing

After a Tecos landing run `node tools/tecos.mjs --pin`. It builds
Tecos main, rewrites `pins.json` and commits both. Then run
`npm run quick`, push `main` and run `npm run release`. It builds the
page, stages `gh-pages`, compares every staged file with the build,
pushes, and compares every public file. It stops on a mismatch.
`npm run release -- --check` compares the public site with this
commit and changes nothing.
