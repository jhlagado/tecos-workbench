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
  terminal. The machine keeps running as you move between Workbench pages.
  Switching browser tabs or focusing another window suspends it. When you
  return, it resumes from the same point. A machine you paused stays paused.
  Keep Workbench in focus while you wait for a long job to finish.

The Workbench is at [workbench.tec-os.org](https://workbench.tec-os.org/). The
Tecos Viewer, the page the Workbench started from, stays at
[jhlagado.github.io/tecos-viewer](https://jhlagado.github.io/tecos-viewer/),
with its standalone single page and its Preview. A card kept in the Viewer
stays there, as browsers keep each site's storage apart: export it from the
Viewer and import it here. [app/README.md](app/README.md) describes the
application's code and [Reading the Workbench](docs/reading.md) follows it
through its files.

## The TEC-1G

The starter card includes Tutankhamen's Snake and the standalone `MON3.SVC`.
Running the MON-3 examples from Tecos needs a compatible runner.
The machine has one keyboard, as the TEC-1G has one matrix: while the machine
has focus, keys go to the matrix keyboard whichever display was clicked, and a
chip on the Emulator page says where keys go. The serial terminal and the phone
keyboard keep their own. Page Up, Page Down, Home and End reach the machine as
Fn with an arrow (on a Mac those keys are fn with an arrow already), which Tecos
sends as `ESC [ 5 ~`, `ESC [ 6 ~`, `ESC [ H` and `ESC [ F`; Shift with an arrow
is `ESC [ 1 ; 2` and the arrow's letter, and Shift with Tab is back-tab,
`ESC [ Z`. Option (Alt) with a letter is Ctrl with it, for the Ctrl keys macOS
keeps for itself. On the matrix, Ctrl with a letter is that letter's key held
with Ctrl, as on the board, so `^C` breaks and TED's `^C` copies. To rebuild
the game, run `TAS SNAKE9 SNAKE9.BIN` from the Tecos prompt.

The emulated board has the 20 by 4 LCD and both displays, the GLCD and the
VDP. The one Tecos's console is on takes the main spot, and the others sit
beside it. `CON LCD`, `CON GLCD` and `CON VDP` at the prompt move the console,
and the displays change places with it; `CON GLCD` and `CON VDP` load their
display service from A: when it isn't loaded. The **Starts on** selector
chooses the display Tecos starts on. A first visit starts on the LCD, whose
console is in the ROM, so the card's `STARTUP.CMD` needs no display line;
starting on the GLCD adds a `CON GLCD` line, and starting on the VDP a
`CON VDP` line with the width from **Columns**. TBUG shares the LCD with the
console and gives it back when it quits. The GLCD has a pale blue-grey look of
the emulator's own (the board's is yellow-green), and its dots change slowly,
as an LCD's do, so text fades in and leaves a brief ghost as it scrolls.

New sessions use 40 columns. Saved 32, 40 or 80-column preferences are
retained. The **Columns** selector provides all three choices. Changing
Columns or Starts on restarts the machine and restores the card's default drives
and startup. Missing, invalid or unavailable saved preferences use 40 columns.

The firmware pin is Tecos `e191bbd`, ABI 6.1 with the character LCD services and the RAM service entry at `BF40h`, MRUN.COM beside the standalone `MON3.SVC`, with every program on the card saying Tecos, whose banner says "Tecos 0.1 for TEC-1G", with TBUG from tbug `8062628` (`tbug NAME`, F1 for help, the Labels view, no key repeats, the first stop in Code), a bare service name read from A: as a COM is, BOUNCE titled BAZ BASIC, BAZC, the BASIC compiler under its new name, `TAS.COM` on every A: volume, the CCP's own pager, 96-byte line history, `CLS` and the prompt `A:SYSTEM>` naming the drive's volume, with or without the shell (ABI 5.6, `TN_PAGE` and `TN_PRMPT`), Shift-Tab as back-tab, with the packed ROM font (glyphs through service 17), services claiming RST 7 alone,
the COM launch vector `COMVEC`, the ROM's name parser exported as `TN_PARSE` (ABI 5.4) and F1-F10 on Fn with a digit key, Page Up, Page Down, Home and End on Fn with an arrow and Shift with an arrow sent as xterm sends it, with the five-volume starter card (SYSTEM, ASM,
BASIC, MON3 and GAMES on A:, WORK on B:, a spare C:) and TBUG from tbug `8062628`, with its symbols built in, which builds with
TAS alone, on the release 1 candidate with BASIC: the Compact font, a cold
40-column console, the squeezed ROM with a small CCP and three drives,
`SHELL.SVC`, the resident shell, in 9 pages, `MON3.SVC`, the standalone compatibility service,
in 12 pages, TED from TED `b2f98bc`, with F9 to build and F5 to run, which keeps its session in `TED.SES`, `TED.ERR` and `TED.PRJ` and its document on the card for files up to 65,535 bytes, TAS from TAS `f1e4dbc`,
which takes several statements on a line and writes Intel HEX, and BAZC, the compiler, from Baza `3f31488` with its runtime from the same commit
and `BOUNCE.BAS` from Baza `7beac04`, BAZ, the BASIC interpreter, from Baza `3f31488`, with the card's `BOUNCE.BAS` and
`TIMES.BAS` in the BASIC style, and the Compact font's notices shipped beside
in the Workbench's footer. Tecos builds one card, and the emulator runs it: the starter
card, 14 MiB, of six volumes on three drives: SYSTEM on A:, WORK (8 MiB,
empty, the work disk) on B:, and the themed volumes ASM, BASIC, MON3 and
GAMES, which `CD A:NAME` puts on A:; C: is a spare drive. Every A: volume
carries the core set, `STARTUP.CMD`, `SHELL.SVC`, `VDP.SVC`, `TED.COM`,
`TBUG.SVC`, `TBUG.HLP` and `TAS.COM`, plus its theme's files. SYSTEM adds
`BAZC.COM`, `BAZC.RTL`, `BAZ.COM`, `MON3.SVC`, `SAMPLE.ASM` and `TIMES.BAS`;
ASM adds `SAMPLE.ASM`, `DEMO.ASM` and `HELLO3.ASM`; BASIC adds BAZC
and its runtime and BAZ with `TIMES.BAS`, `BOUNCE.BAS`, `CAVERNS.BAS` and
`CAVERNS.TXT`; MON3 adds `MON3.SVC` with `SNAKE9.ASM`, `SNAKE9.BIN`
and `HELLO3.ASM`; and GAMES holds the finished programs, `CAVERNS.COM`,
`BOUNCE.COM`, and `SNAKE9.BIN` with `MON3.SVC`. The card's `STARTUP.CMD` loads
`SHELL.SVC` first, so the shell holds the prompt when SYSTEM is selected on A:, and the
prompt names the drive and its volume, `A:SYSTEM>`. The shell has `CD`, which
changes the directory presented by a drive (`CD A:GAMES`, `CD ?` to list them), `COPY`, `DEL`,
`SERVICES`, `CLS`, `ECHO` and `PAUSE`, `DIR` with a row for each file, its
whole name and its size, as `SHELL.SVC       4224`, then the count, the bytes
and the drive's free space (`DIR /W` is the ROM's wide listing), the
`[more]` pager in `TYPE` and `DIR`, history on Up/Down and ^W/^N, and lines of
several commands, joined by `!` (always go on) or ` &` (go on if the last one
succeeded). The ROM's own prompt provides `CD`, `DIR`, `ERA`, `REN`,
`TYPE`, `CON` and `UNLOAD`; Tecos's
[docs/shell.md](https://github.com/jhlagado/tecos/blob/0ceac781c1fc/docs/shell.md)
has the rest. The shell's eleven pages leave 43,776 bytes of TPA
with three drives (the word at `0006h` is `AC00h`), seven pages more than the
eighteen-page shell left. `DIR`, `COPY` and `SERVICES` live in an overlay the
shell reads from its own file, on the drive it was loaded from, when one of them runs.
After `CD A:ASM`, `TAS DEMO` then `DEMO` build and run the
hardware demo, and `TED DEMO.ASM` reads it; `TAS SAMPLE` and `SAMPLE` build
and run a first program. After `CD A:BASIC`, `BAZC TIMES` and `TIMES` build one in BASIC, and `BAZC
BOUNCE` and `BOUNCE` a sprite game on the VDP: tap W, A, S and D or the
arrow keys to steer, Q to quit. BAZC shows a spinner while it compiles. In
`TED TIMES.BAS`, F5 runs it under BAZ and comes back to TED; F9 builds it.
GAMES has `CAVERNS` and `BOUNCE` ready to run. Build the source-only MON-3
example with `TAS HELLO3 HELLO3.BIN`, or use `TAS HELLO3 HELLO3.HEX` for
Intel HEX. Install `MON3.SVC` at the Tecos prompt before using a compatible
runner. The service and its client interface live in
[tecos-mon3](https://github.com/jhlagado/tecos-mon3).

## BASIC Caverns

Select the VDP at **80 columns**, type `BAZC CAVERNS` to compile the supplied
source, then `CAVERNS` to play. The 35,968-byte executable is created on your
card; it is not preinstalled. `TYPE CAVERNS.TXT` gives instructions and
`TED CAVERNS.BAS` opens the author-refined BASIC source. The matching BAZC
compiler/runtime pair is on the card; compilation works with the shell resident.
The game includes its selected runtime rather than loading BAZC.RTL separately.
QUIT followed by N returns to the shell. Returning home banks treasures and
shows the score while permitting more exploration. Developer checkpoints are
separate from this public source-only disk; there is no in-game SAVE command.
The listing uses ten-step line numbers, uppercase keywords and lowercase
variables, leaving room for reader experiments. The assembly Caverns80
comparison remains development-only.

A starter card made before an update keeps its files: New starter card makes
one with the refreshed files, and Export image keeps a copy of the old one.
The firmware tests include a complete quest, a 54-room tour and the exact TED
copy/edit/save/build/run/reopen exercise; these are emulator results.
Physical-board and author gameplay review remain separate.

Saved cards with `SHELL.SVC` retain that copy. The eleven-page shell needs a
ROM at ABI 5.4 or later and refuses to install on an older one.

## Drives and the card in the emulator

The Emulator page's drives line, and the running card's Card page, show each
volume on the drive the running machine has it on, so after `CD D:GAMES` they
show `D: GAMES`. A reset keeps the drives as `CD` left them. After
`CD A:GAMES`, a reset can give the bare `A>` on GAMES. The ROM's `CD ?`,
`CD A:SYSTEM`, `USER 0` and `SHELL.SVC` restore the shell; the Emulator page
says so under **Recover the shell**. Power cycle restores the card's default
drives and startup.

A card with no `SHELL.SVC` on A: and no `MON3.SVC` that is entered as it
installs, as a card saved before the shell is, is brought up to date as the
emulator powers it on: it gets the starter card's `SHELL.SVC`, and the
starter's `MON3.SVC` in place of its own if it has one, and `SHELL.SVC` goes
first in `STARTUP.CMD`. The serial pane says what was written, and the card's
other files and its volumes are as they were. So taking off both `SHELL.SVC`
and `MON3.SVC` brings the shell back at the next power-on, while a card whose
`SHELL.SVC` alone was taken off keeps today's `MON3.SVC` and is left at the
ROM's bare prompt. If the files can't be written, a full A: for one, or the
starter card can't be fetched, the card boots without the shell and the serial
pane says why; the next power-on tries again.

Starting a card in the emulator saves it as a new version, and what Tecos
writes is saved into that version every few seconds, so the version from
before the run is kept. While a card is in the emulator it can't be deleted.
Files added or deleted on its Card page go on the card only while Tecos waits
at its prompt: the change is saved, then the machine resets, as a reset clears
Tecos's block cache. Change card powers off, puts the other card in and powers
on, as on the board.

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
for Enter before normal commands resume. Reset, Power cycle, Change card, a
change to the running card's files and a change of Columns or Starts on restart
the machine and discard writes still in its RAM cache and unclosed application
work. Check and resolve disk errors before restarting.

## Building and testing

[Qualification](docs/qualification.md) records the pin, its ROM and the tests
that passed on it.

Tecos is a submodule at `tec-os/`, and its commit there is the pin. The
Workbench imports Tecos's machine, card and recipe libraries from it and holds
no copy of them. `pins.json` holds the SHA-256 of the ROM, of each file on the
card and of the starter recipe's canonical form, as Tecos's build at the pin
gives them. The application's own dependencies are in `app/`; the tests take
the runtime, esbuild and Playwright from `tec-os/node_modules`, which
`npm run tecos` installs.

`npm run tecos` needs read access to seven repositories: jhlagado/tecos, the `tec-os` submodule, at the pin, and the six its
inputs come from, at the commits Tecos's `test/inputs.json` pins: jhlagado/tas (`e153f0b` for `TAS.COM` and the runner),
jhlagado/ted (`716ce03` for `TED.COM`), jhlagado/baza (`5ddbc30` for the compiler, the runtime and `BAZ.COM`, `7beac04` for
BOUNCE), jhlagado/tbug (`8062628` for `TBUG.SVC` and `TBUG.HLP`, its Preview build), jhlagado/tecos-mon3 (`332379b` for
`MON3.SVC` and `MRUN.COM`) and jhlagado/debug80-tec1g-mon3 (`000c052`, MON-3's ROM and sources). Without that access, supply the inputs in `tec-os/.inputs/`.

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
  `TAS.COM` from TAS, `TED.COM` from TED, `BAZC.COM`, `BAZC.RTL`, `BAZ.COM` and `BOUNCE.BAS` from Baza and MON-3's ROM and sources,
  each from its variable there (`TAS_COM`, `BAZC_COM` and the rest) when set, else `tec-os/.inputs/`, else a pinned sibling checkout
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

Browser save and stored-card scenarios have individual entry files so each
scenario has its own process lifetime. Shared helpers register no tests.
Stored-card setup reuses its seed tab for a fresh application document after
the native storage transaction completes.

## TBUG, the LCD debugger

The starter card carries TBUG.SVC and TBUG.HLP on every A: volume. At the
prompt, type `tbug name` for a COM on the card, such as `tbug step`; from B:, `tbug step` still finds A:TBUG.SVC. TBUG's first
stop opens in Code. Keys typed while the machine has focus, the serial pane and the
phone keyboard aside, go to the matrix with their Shift or
Ctrl, whichever display was clicked, and F1 to F10 go as Fn with a digit (F10
as Fn+0), as on the TEC-1G. On a Mac, press fn with the F-key unless the
keyboard sends standard function keys. The matrix doesn't repeat: a key held
is one press, and it lifts at its keyup. TBUG's keys:

- C, R, L, S and M open Code, Registers, Labels, Stack and Memory; Tab and
  Shift+Tab cycle them.
- F1 opens help. F5 runs, or runs to the selected line; F6, F7 and F8 step
  out, over and in (F8 also into RST 08h to 28h).
- Space sets or clears a breakpoint in Code and Labels.
- Enter follows a jump or call in Code, opens a label in Code from Labels,
  edits in Registers and Memory (as E does), and opens a Stack slot in Memory.
- A opens Memory at the selection's address. In Memory, B, D, H, X and Y jump
  to the byte at BC, DE, HL, IX and IY.
- P goes to PC: Code's top row, Registers' PC field, or PC's byte in Memory.
- Left and Right pan Code's selected line, and move Memory's cursor.
- G goes to an address; F in Labels finds a label by the start of its name.
- Esc goes back through up to four places. Q quits, after "Quit TBUG? Y/N".
- W saves the program as it is in memory over its own COM file, after
  "Save NAME.COM? Y/N". Leave a Text edit, F or G with Esc first.
- Ctrl+Esc held breaks in at the next BDOS call, during F7 and F6 too. The [TBUG book](https://tec-os.org/tbug/) walks through a first
session.

The TBUG browser tests, in `test/tbg/`, are part of `npm test`. The first
assembles the book's STEP.ASM with TAS on the card, starts it with `tbug step`, steps,
sets a breakpoint and checks the labels from STEP.TBG. The second drives Code,
G, Esc, F5 to a line, step out and the help pages, and the third the one keyboard
shared by the screen and the LCD. The fourth loads MON3.SVC, builds SAMPLE,
changes its greeting in Text, saves it with W, and runs the changed SAMPLE
from the prompt and after a power cycle.
