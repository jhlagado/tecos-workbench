# The Workbench application

The Workbench's application. It has the shell every page sits in (the
menu bar, the page navigation, and a status bar naming the card in the
emulator and the state of the browser's storage) and three pages, each at its
own hash route:

| Address | Page |
| --- | --- |
| `#/` | Cards, the front page: the card library |
| `#/cards/<id>` | One card: its volumes and files |
| `#/emulator` | The TEC-1G running Tecos, with a card from the library |

## Cards

The card library lives in the browser's IndexedDB, in the database
`tecos-workbench`: a record for each card and the last three versions of its
image. Every change to a card (a file added or deleted) saves a new version
and drops the oldest. A first visit starts the library with the starter card;
after that, Create starter card, New blank card, Import image and Duplicate add
cards, and Export image saves one to disk as `NAME.img`. A `.img` file dropped
on the Cards page is imported; files dropped on a card's file list are added to
the volume shown, in user area 0, under their CP/M names. A blank card
contains empty WORK (A:, 2 MiB), STORE (B:, 2 MiB) and SYSTEM (C:, 8 MiB)
volumes. Import loads the Tecos container from an SD image and leaves the
rest of the image on disk.

Tecos's own library reads and writes the cards: the container, its CP/M
volumes and the starter recipe come from the `tec-os` submodule (`@tecos` in
`vite.config.ts`), with their types in `src/tecos/modules.d.ts`. The
application has no card format of its own.

## The emulator

The TEC-1G is a plain module, `src/emulator/emulator.mjs`: one machine for as
long as the page is open, running Tecos's ROM through the Workbench board in
`src/machine/machine.mjs` at the repository root, with the modules for keys, screens, the guest cache and
saving from the `src/` folder at the top of the repository (`@core` in
`vite.config.ts`), which the machine tests also use. The Emulator page attaches
its screens, front panel and serial console to it, and the machine keeps
running while another page is shown; the status bar names its card.

The emulator runs a card from the library: the one used last when it first
starts, or the one Run in emulator names. Starting a card saves it as a new
version, and what Tecos writes is saved into that version every few seconds,
so the version from before the run is kept. While a card is in the emulator,
it can't be deleted, and its Card page shows the volumes on the drives the
running machine has them on. Files added or deleted there go on the card only
while Tecos waits at its prompt: the change is saved, then the machine resets,
as a reset clears Tecos's block cache. Change card powers off, puts the other
card in and powers on, as on the board.

The board has the LCD and both displays. The Emulator page puts the one
Tecos's console is on (the machine's `consoleDisplay()`, read while Tecos waits
for input) in the main spot and the others beside it, moving the canvases
between the spots rather than rebuilding them. The GLCD is drawn dot by dot, with the backlight between the
dots and a few dots of glass around them, at a whole number of screen pixels a
dot; each dot's shade eases toward what the machine set, so it changes as
slowly as an LCD.

Keys go to the TEC-1G's matrix while the machine has focus (the screens, the
front panel, or nothing); anywhere else they are the page's, so menus and
dialogs keep theirs. A chip on the Emulator page says which. The serial
terminal and the phone keyboard keep their own keys.

## Building

The application takes Tecos's ROM and symbols (under `roms/`) and the starter
card's recipe and files (under `starter/`, where the browser builds the card)
from Tecos's build; `tecos-assets.mjs` places them beside the page and
resolves the machine's runtime through the submodule. So build Tecos first, at
the top of the repository:

```sh
git submodule update --init
npm run tecos    # build Tecos at its pin and check it against pins.json
```

Then, here:

```sh
npm install
npm run build    # type-check, then build into dist/
npm run check    # drive the built pages in Chromium
```

The build stops if Tecos's files don't match `pins.json`, or the guest profile
in `src/guest-profile.json` doesn't match the ROM. It writes `dist/build.json`
last, naming both commits, whether each tree was clean and every file's hash,
and the page's footer says which commits it was built from. `npm run check` needs Playwright and Chromium on the
machine; it starts its own preview server on port 4173, and each run starts
with an empty browser profile.

## Preact, written as React

The code imports `react` and `react-dom`. In `package.json` both names point at
Preact's compatibility layer, and `tsconfig.json` points their types the same
way. `src/preact-timing.ts` runs effects straight after rendering, as React
does after a click or a key; without it, a key pressed in the frame a menu
opens is lost.

To switch to React: give `react` and `react-dom` React's own versions in
`package.json`, add `@types/react` and `@types/react-dom`, replace
`@preact/preset-vite` with `@vitejs/plugin-react` in `vite.config.ts`, remove
the `react` paths and `jsxImportSource` from `tsconfig.json`, and delete
`src/preact-timing.ts` and its import. No other source changes.
