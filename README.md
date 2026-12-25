# Tecos Workbench

A web application for building and managing the TEC-1G's SD cards and their
files, with the TEC-1G running Tecos as one of its pages. Everything runs in the
browser: the cards are kept in the browser's own storage, and nothing is sent
anywhere.

It has three pages:

- **Cards**, the front page: the card library. New starter card, New blank
  card, Import image and Duplicate add cards; Export image saves one to disk as
  `NAME.img`. The browser keeps the last three versions of each card.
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

Type `CMDR` at the LCD prompt to open Commander. Open **Commander
keys** below the LCD to use its labelled function keys with a mouse or
touch screen. **Command** sends Ctrl+Enter and **Mark** sends Space.
The keys go to the TEC-1G matrix.

The emulated board has the 20 by 4 LCD and both displays, the GLCD and the
VDP, each in a pane of its own. The LCD heads the right column, above the
front panel and serial. The GLCD and the VDP share the left column, the one
used last on top. `CON LCD`, `CON GLCD` and `CON VDP` at the prompt move the
console, and the display it moves to opens its pane and comes to the top.
`CON GLCD` and `CON VDP` load their display service from A: when it isn't
loaded. The next power-on starts where the console last was, and the page sets
the display line in the card's `STARTUP.CMD` to match. A first visit starts on
the VDP. The GLCD has a pale blue-grey look of the emulator's own (the board's
is yellow-green), and its dots change slowly, as an LCD's do, so text fades in
and leaves a brief ghost as it scrolls.

The VDP starts at 40 columns. `CON VDP 32`, `CON VDP 40` and `CON VDP 80` set
its width, and the next power-on keeps it.

The Tecos ROM (ABI 6.10) runs `STARTUP.CMD`, scripts and command chains.
On a new starter, `SHELL.COM` provides the prompt and file commands.
Try `DIR` or `DIR /W` to list files. Programs can use the shell's memory
while they run. When they finish, Tecos reloads the shell. Type `EXIT`
for the recovery prompt and `SHELL.COM` to restart the shell.

Type `LIVE HELLO` on A:SYSTEM and watch the LCD. Allow about 20 seconds. Press E to edit and
Esc from the listing to return to Debug. S saves both HELLO.COM and
HELLO.TBG. Keep them together when you move a project. Q quits.
See [Workbench with LIVE](docs/live-starters.md) for help and export.

The starter card has seven volumes. Use `CD ?` to list them. SYSTEM
starts on A: and WORK on B:, and `CD A:ASM` or `CD A:BASIC` puts another
on A:. `CD A:SYSTEM` returns to SYSTEM. SYSTEM, ASM and BASIC each have
the same core: the shell, both display drivers, TAS, TED, TC, LIVE,
LIVEX and `MON3.SVC`. WORK starts empty. The card holds sources,
not programs built from them: each example is built on the card.

CMDR, TED and TAS hold the source of those three programs. `CD C:CMDR`
then `C:` goes to one, `A:TED TC.ASM` edits a file, and `BUILD` makes
`CMDR.COM` and its debug record, `CMDR.TBG`, beside its source in one and a
half to two and a quarter minutes. `CMDR` then runs that copy. A:'s programs
stay as they were. Start the editor there as `A:TED`: a TED built on the
volume and started by its name can't build there, and F9 ends with `build did
not finish`. A card saved earlier has no CMDR, TED or TAS volume. A new
starter card has them.

On SYSTEM and on ASM, `TAS SAMPLE` and `SAMPLE` build and run a first
program. After `CD A:ASM`, `TAS DEMO` then `DEMO` build and run the
hardware demo, and `TED DEMO.ASM` reads it. `TAS LIFE` then `LIFE` runs
the Game of Life in assembly. An `.MN3` file is a MON-3 program, which runs by
its name from any drive once `MON3.SVC` is loaded. `TAS SNAKE9 SNAKE9.MN3`
then `SNAKE9` plays Tutankhamen's Snake on the 8 × 8 LEDs, and
`TAS HELLO3 HELLO3.MN3` then `HELLO3` runs the MON-3 LCD example. The service
is in Tecos, under
[services/mon3](https://github.com/jhlagado/tecos/tree/main/services/mon3).

After `CD A:BASIC`, `BASE TIMES` opens the first BASIC program in the
editor. Ctrl-R runs it, and Ctrl-B saves and compiles it and returns to
the editor. From the shell, `BASEC TIMES` and `TIMES` build and run it,
and `BASEC BOUNCE` and `BOUNCE` build a sprite game on the VDP: tap W, A,
S and D or the arrow keys to steer, Q to quit.

## BASIC Caverns

Select the VDP at **80 columns**, type `CD A:BASIC`, then `BASEC CAVERNS` to compile the supplied
source, then `CAVERNS` to play. The 35,328-byte executable is created on your
BASIC volume. `TYPE CAVERNS.TXT` gives instructions and
`TED CAVERNS.BAS` opens the author-refined BASIC source. The BASEC
compiler and its runtime are on the card.
The game includes its selected runtime rather than loading BASEC.RTL separately.
QUIT followed by N returns to the shell. Returning home banks treasures and
shows the score while permitting more exploration. Developer checkpoints are
separate from the distributed game. There is no in-game SAVE command.
The listing uses ten-step line numbers, uppercase keywords and lowercase
variables, leaving room for reader experiments. The assembly Caverns80
comparison remains development-only.

The firmware tests include a complete quest, a 54-room tour and the exact TED
copy/edit/save/build/run/reopen exercise; these are emulator results.
Physical-board and author gameplay review remain separate.

## Keeping a card current

Each power-on brings a saved card's programs and services up to the
starter card the site serves. Every `.COM`, `.SVC`, `.HLP` and `.RTL` file
the starter card ships is written onto each volume that ships it, where the
card lacks it or holds other bytes. A writable program of your own with
one of those names, on a volume that ships it, is replaced too: your own
build of `TED.COM` on ASM, say. Mark it read-only to keep it. Sources, text
files, `STARTUP.CMD`, edited HELLO projects, files marked read-only and
files with other names stay as they are. If the starter card can't be
fetched within 15 seconds, the card boots with its own programs, the serial
terminal says why and the next power-on tries again. On a first visit the
same deadline applies to the visit's own starter card, and a card put in
meanwhile goes in at once.

A card keeps its shell choice when the display changes, and a card that
started at the bare prompt still does so. Workbench, LIVE and Preview each
keep their own library and serve their own starter card.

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

[Qualification](docs/qualification.md) records earlier firmware pins and test runs.

Tecos is a submodule at `tec-os/`, and its commit there is the pin. The
Workbench imports Tecos's machine, card and recipe libraries from it and holds
no copy of them. `pins.json` holds the SHA-256 of the ROM, of each file on the
card, with a source volume's under the volume's name as in `TED/ABI.INC`, and
of the starter recipe's canonical form, as Tecos's build at the pin gives
them. The application's own dependencies are in `app/`; the tests take
the runtime, esbuild and Playwright from `tec-os/node_modules`, which
`npm run tecos` installs.

The build needs the pinned Tecos submodule and the inputs recorded in
`tec-os/test/inputs.json`. These include the LIVE files from
tecos-live at `40c389f`. Supply local inputs in `tec-os/.inputs/`
if the repositories are unavailable.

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
  canonical digest. It runs Tecos's `npm run inputs` first, which takes the inputs Tecos's `test/inputs.json` pins, among them
  the trial modules from tecos-live and the TBG4 `TAS.COM` from TAS, `TED.COM` from TED, `BASE.COM`, `BASEC.COM` and `BASEC.RTL` from BASEC, `BOUNCE.BAS` from Baza and MON-3's ROM and sources,
  each from its variable there (`TAS_COM`, `BASEC_COM` and the rest) when set, else `tec-os/.inputs/`, else a pinned sibling checkout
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
- `node tools/preview.mjs <tecos-ref>` builds the Workbench Preview from any Tecos commit, branch or tag, in about half a
  minute and without the checks a pin takes; its tests follow. It works in a worktree beside this repository
  (`../tecos-workbench-preview`), so this checkout's pin is untouched, and writes the page to
  `../tecos-workbench-preview-dist`, which is published as `preview/` on `gh-pages`:
  [workbench.tec-os.org/preview/](https://workbench.tec-os.org/preview/). The Preview keeps its cards and settings apart
  from the Workbench's, so a first visit there makes a starter card from that Tecos, and it says it is the Preview.
- `npm test` builds the application and runs every test against it;
  `npm run quick` runs the bundle and the serial board's boot, in seconds. Both
  need `npm run tecos` and the application's `npm install` first.

Browser tests normally use Playwright's installed Chromium. Where browser
downloads are unavailable, `TEST_CHROMIUM=/usr/bin/chromium npm test` selects
an installed real Chromium explicitly. Record its version with the test result;
this is not qualification of Playwright's separately distributed browser build.

For a complete strict run under Origo's shared memory guard, use
`TEST_CHROMIUM=/path/to/chromium npm run test:strict`. Each test entry file
runs once in a fresh Node process with the existing assertions and strict
input requirements. The enclosing guard covers the entire suite. Set
`TEST_REPORT_DIR` to a fresh empty directory to retain every per-file TAP
and the verified `full-suite.json` aggregate; otherwise a temporary directory
is created. Missing, changed, incomplete, failed or skipped evidence refuses
qualification.

Browser save scenarios have individual entry files so each scenario has its
own process lifetime. Shared helpers register no tests. Save setup reuses its
seed tab for a fresh application document after the native storage
transaction completes.
