# The Workbench application

The Workbench's own application, growing here beside the viewer's files until
it reaches parity with the viewer. It has the shell every page sits in (the
menu bar, the page navigation, and a status bar naming the card in the
emulator and the state of the browser's storage) and three pages, each at its
own hash route:

| Address | Page |
| --- | --- |
| `#/` | Cards, the front page: the card library |
| `#/cards/<id>` | One card: its volumes and files |
| `#/emulator` | The TEC-1G running Tecos; until it moves here, a link to the viewer at its own address |

## Cards

The card library lives in the browser's IndexedDB, in the database
`tecos-workbench`: a record for each card and the last three versions of its
image. Every change to a card (a file added or deleted) saves a new version
and drops the oldest. A first visit starts the library with the starter card;
after that, New starter card, New blank card, Import image and Duplicate add
cards, and Export image saves one to disk as `NAME.img`. A `.img` file dropped
on the Cards page is imported; files dropped on a card's file list are added to
the volume shown, in user area 0, under their CP/M names.

Tecos's own library reads and writes the cards: the container, its CP/M
volumes and the starter recipe come from the `tec-os` submodule (`@tecos` in
`vite.config.ts`), with their types in `src/tecos/modules.d.ts`. The
application has no card format of its own.

## Building

The starter card is built in the browser from Tecos's recipe and files, which
`starter-card.mjs` places under `starter/` beside the page. They come from
Tecos's build, so build Tecos first, at the top of the repository:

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

The build stops if Tecos's files don't match `pins.json`, by the same check the
emulator's build uses. `npm run check` needs Playwright and Chromium on the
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
