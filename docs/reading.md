# Reading the Workbench

This repository is a web application for the TEC-1G's SD cards, with the
TEC-1G running Tecos as one of its pages. The application's code is here. Firmware implementation and the shared
machine, card and file-system libraries are in the `tec-os/` submodule.

## 1. Establish the version

The gitlink at `tec-os/` selects firmware commit
`e191bbd493014b2c5faf52927db2d24fad1b9885`, ABI 6.1, with every program on the card saying Tecos, whose banner says "Tecos 0.1 for TEC-1G", with TBUG from tbug `8062628` (`tbug NAME`, F1 for help, the Labels view, no key repeats, the first stop in Code), a bare service name read from A: as a COM is, BOUNCE titled BAZ BASIC, BAZC, the BASIC compiler under its new name, `TAS.COM` on every A: volume, the CCP's own pager, line history, `CLS` and labelled prompt (ABI 5.6), Shift-Tab as back-tab, F1-F10 on Fn with a
digit key, Page Up, Page Down, Home and End on Fn with an arrow, Shift with an arrow sent as xterm sends it, the ROM's name parser exported as `TN_PARSE` (ABI 5.4), TBUG with its symbols built in,
cooperative housekeeping and ROM CD recovery, built with TAS alone, on the
release 1 candidate with BASIC: the Compact font, a 40-column cold console,
the squeezed ROM with a small CCP and three drives, `SHELL.SVC`, the
9-page resident shell, whose `DIR`, `COPY` and `SERVICES` are read from its file as an overlay, with `CD`, the sized `DIR` and the prompt
`A:SYSTEM>`, TED from TED `b2f98bc` with F9 to build, F5 to run and its language table and its
session in `TED.SES`, `TED.ERR` and `TED.PRJ`, which keeps
the document on the card for files up to 65,535 bytes, TAS from TAS `f1e4dbc`
with chained lines and Intel HEX output, BAZC, the compiler, from Baza `3f31488` with
its runtime from the same commit, BOUNCE from `7beac04`, BAZ, the interpreter, from `3f31488`, and the 19-page
`MON3.SVC`. Tecos builds one card, the starter card, of five
volumes, and the emulator runs it. Its `STARTUP.CMD` loads `SHELL.SVC`, which then
holds the prompt: `CD`, `COPY`, `DEL`, `DIR` with a row of name and size for
each file, the `[more]` pager,
the history on Up/Down and ^W/^N, and lines joined by `!` and `&`. The card also holds
`MON3.SVC` and `HELLO3.ASM`, a small MON-3 program's source. At the CP/M
prompt, `TAS HELLO3 HELLO3.BIN` builds its binary, or `TAS HELLO3 HELLO3.HEX`
its Intel HEX; then `MON3.SVC`, `LOAD HELLO3.BIN` (or `LOAD HELLO3.HEX`) and
`GO` show HELLO3's four lines on the LCD. The ROM's
basic `CD` remains available if a reset starts without the shell: `CD ?`,
`CD A:SYSTEM` and `SHELL.SVC` restore the starter's shell.
[Qualification](qualification.md) records the dependency, receiving scope and historical baselines.
[pins.json](../pins.json) holds the expected ROM, card-file and canonical
recipe digests.
ROM means read-only memory, containing the firmware image.

The [Compact font and cold 40-column offer](compact-source-offer.md) is
received in this pin. The emulator retains a saved width of 32, 40 or 80
columns and uses 40 when that preference is missing, invalid or unavailable;
a new session starts at 40.
A newer firmware checkout elsewhere does not change this dependency.

## 2. Follow the application's startup

[app/index.html](../app/index.html) holds the element the application renders
into. [app/src/main.tsx](../app/src/main.tsx) follows the system's light or
dark setting and renders [App.tsx](../app/src/App.tsx): the shell every page
sits in, [Shell.tsx](../app/src/shell/Shell.tsx), and three pages at hash
routes, Cards (`#/`), one Card (`#/cards/<id>`) and the Emulator
(`#/emulator`), from [app/src/pages/](../app/src/pages/).

The card library is [app/src/cards/store.ts](../app/src/cards/store.ts). It
loads the cards from IndexedDB through [db.ts](../app/src/cards/db.ts), keeps
the list in memory, and writes every change through: each change saves a new
version of the card's image and drops the oldest of three. On a first visit it
starts the library with the starter card, which
[app/src/tecos/card.ts](../app/src/tecos/card.ts) builds from Tecos's recipe
through Tecos's own container and CP/M libraries.

The machine is [app/src/emulator/emulator.mjs](../app/src/emulator/emulator.mjs):
one module, one machine, for as long as the application is open. The Emulator
page's first `attach()` starts the card used last. `insert` checks the card,
starts its run (which saves it as a new version), prepares it for the chosen
display and width, loads the ROM and symbols, then creates a `Machine`. The
frame loop steps that machine and renders its state; it keeps running while
another page is shown, and `detach()` only lets the page's elements go.
Lifecycle requests queue in `lifecycle()`, so a slow earlier request cannot
publish over a later choice. Guest execution is suppressed during each turn;
the user's Pause/Run intent remains separate. Reset calls the existing
machine's reset method. Power cycle creates a new machine with the current
card. Columns and Display use that power-on path. Change card powers off, puts
the other card in and powers on.

The width and display preferences use browser localStorage. The cards use
IndexedDB, in the database `tecos-workbench`.

## 3. Connect the controls to the display

The rendering and keyboard sections of
[emulator.mjs](../app/src/emulator/emulator.mjs) hold the machine's event
handlers, which `attach()` adds to the Emulator page's elements. The page has one keyboard, as the TEC-1G has one matrix: a key
typed anywhere on the page takes the matrix-keyboard route, whichever display
was clicked, and only the serial terminal, the phone keyboard and the page's
controls keep their keys, the serial terminal by the serial route. [src/keys.mjs](../src/keys.mjs) says what each
browser key sends, an arrow on the screen being the matrix's own arrow key,
Shift with an arrow or Tab and the page keys that key held with Shift or Fn
(`queueInput` puts them in the machine's queue by `enqueueKey`),
and moves the queued keys on as the frame loop steps the machine. A matrix key
stays down while it is held, and once let go until Tecos's scan has read it,
or a twentieth of a second after another reader such as TBUG has read it; a
key held is one press, and keys typed together queue. Tecos scans the matrix only
while CON: is CRT: or UC1:. Under `CON TTY` or `CON BAT` the page holds a
matrix key for a tenth of a second and then lets it go, so a key nothing reads
doesn't hold up the keys behind it, and a key a MON-3 program read, whose
release nothing clears once the program ends, doesn't either. The next key
waits as long again with no key down, so a program that reads the matrix
itself never sees two keys go down back to back. Until startup is over, and on
CRT: and UC1:, keys wait for Tecos's scan. Touch input passes through the
hidden text field and the extra keys the Emulator page defines.

[src/vdp.mjs](../src/vdp.mjs) renders 80-column text, 40-column text and
Graphics I from video registers and video memory. Other modes use the runtime's
framebuffer. `emulator.mjs` also draws the front-panel digits, lights and displays.
The VDP, the video display processor (on the board, a PICO9918 card), is the
main video display. The GLCD, the graphics liquid crystal display, is the
other: a board has one or the other, and the Emulator page shows whichever it
has in the same place.
The firmware's console and device routines remain in `tec-os/src/` and
`tec-os/drivers/`.

## 4. Trace a card change

The Card page, [CardPage.tsx](../app/src/pages/CardPage.tsx), shows a card's
volumes and lists the chosen volume's files. For the card in the emulator it
shows each volume on the drive the running machine has it on, read from
Tecos's `DRVIDX`. Upload and Delete change a copy of the card's image through
[card.ts](../app/src/tecos/card.ts). For a card in the library the copy is
saved as a new version. For the card in the emulator the change goes through
the emulator's `editCard`, and only while Tecos waits at its prompt, when it
has written what it was writing: the changed card is saved, then the machine
resets, as a reset clears Tecos's block cache (WB-6).

[src/text.mjs](../src/text.mjs) decides, for each file copied onto or off the
card, whether it is CP/M text. By default a file is text only when its bytes
are: printable ASCII with TAB, LF, FF and CR, and a final ^Z, plus bytes from
80h for a text type such as `.ASM`, `.BAS`, `.Z80` or `.TXT`. Text goes on with
CRLF line ends and ^Z padding. A file on the card comes off as text only when
nothing but ^Z and 00h follows its first ^Z, or, with no ^Z, when its 00h
padding lies within its last record; it comes off with LF line ends.
`.COM`, `.SVC`, `.RTL`, `.BIN` and any file with other bytes are copied as
they are. A short binary whose bytes all happen to be text can still pass
for text; "binary, as it is" copies it unchanged. The Copy as control forces
text or binary instead, for Upload and for Download.

[src/persistence.mjs](../src/persistence.mjs) serializes owned snapshots of
the running card for every save. Card epochs and revisions distinguish current
bytes from an older completed snapshot. Writer admission captures the token and
an owned copy before any asynchronous database open; later autosave intents
coalesce rather than retaining another full image each tick. Staged operations
hold the writer through transaction completion and publication. Obsolete
machine callbacks and continuations cannot dirty or resume a replacement image.
The emulator saves the run's writes into the run's version with `saveRun`,
which refuses if the card is no longer in the library as the run started it.
Save success means the IndexedDB transaction's `oncomplete`, not a request's
success, and only completion for the still-current card shows Saved.

[src/guest-cache.mjs](../src/guest-cache.mjs) passively observes selected normal
steps in the existing instruction loop. Its [binding profile](../src/guest-profile.json)
checks the full ROM, symbol map, opcode spans and physical-memory configuration.
It reads small cache metadata only at validated returns/default-input/report
boundaries; arbitrary PCs and mismatched state cannot invent a clean sample.
A nonlocal exit or custom hook can leave the last check stale. Observed errors
survive unrelated refreshes; host reset starts a new observation epoch. These
internal firmware symbols are not a public flush/status API.

Guest cache, current SD bytes and completed browser storage are separate facts.
Failed guest writes can remain pending at an input wait; neither a prompt nor
a zero count completes an application's unclosed file. Download and Export
image read the current card bytes and never drain RAM. While paused, browser
saving can complete but guest housekeeping cannot run.

## 5. Follow the build and its checks

[package.json](../package.json) names the commands; `build`, `dev`, `preview`
and `check` run the application's own, in [app/package.json](../app/package.json).

- [tools/tecos.mjs](../tools/tecos.mjs): build firmware and media with TAS,
  preparing its host runner when it is missing, then check the submodule pin,
  clean state, ROM/card-file digests and the starter recipe, structurally and
  by its pinned canonical digest.
- [app/vite.config.ts](../app/vite.config.ts) and
  [app/tecos-assets.mjs](../app/tecos-assets.mjs): the Vite build. Before it
  bundles anything it runs the same Tecos check and the guest profile's binding;
  it places the ROM, derived symbols, recipe and card files beside the page,
  puts the build label and the Compact font's notices in the page's footer,
  and writes `dist/build.json` last, naming both commits, whether each tree was
  clean and every file's hash. A failed build leaves no `build.json`.

The tests run against `app/dist`, which the first test to need it builds. For
reading, [web-bundle](../test/web-bundle.test.mjs) checks the bundle, and
[boards](../test/boards.test.mjs) follows card boot on the supported boards.
[worked-example](../test/worked-example.test.mjs) follows the card's sample
through assembly and editing. [stored-cards](../test/stored-cards.test.mjs) and
[web-store](../test/web-store.test.mjs) cover the library in the browser, and
[library-store](../test/library-store.test.mjs) its IndexedDB layer's failures.
[emulator-lifecycle](../test/emulator-lifecycle.test.mjs) runs `emulator.mjs` in
Node with its lifecycle, saving and run loop real and the rest controlled, by
[test/lib/emulator-harness.mjs](../test/lib/emulator-harness.mjs).
[single-page](../test/single-page.test.mjs) checks that the build boots with no
request but to its own site, and [held-key](../test/held-key.test.mjs) the
matrix keys under `CON TTY`, on CRT: and at the GLCD board's start.
[persistence](../test/persistence.test.mjs) exercises writer/token boundaries.
[Guest cache units](../test/guest-cache.test.mjs) are distinct from
[actual CPU returns](../test/guest-cache-runtime.test.mjs) and
[actual failure/callback traces](../test/guest-cache-errors-runtime.test.mjs).
[Browser pending data](../test/guest-save-feedback-browser.test.mjs) and
[real transactions/costs](../test/guest-save-transaction-browser.test.mjs)
exercise the Emulator page; representative cost bounds are recorded in the test
fixture. [test/tbg/](../test/tbg/) drives TBUG on the Emulator page. The shared
setup in [test/lib/page.mjs](../test/lib/page.mjs) relates the built assets to
the machine and card helpers, [serve.mjs](../test/lib/serve.mjs) serves the
build with a card already in its library, and
[workbench.mjs](../test/lib/workbench.mjs) drives its pages.

The separate [qualification engineering sources](../tools/qualification/README.md)
are inactive work. They are outside the ordinary test command and supply no
new native qualification.
