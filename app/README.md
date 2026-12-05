# The Workbench application

The Workbench's own application, growing here beside the viewer's files until
it reaches parity with the viewer. For now it holds the first build step: a
check that shadcn/ui's menu bar, dialog, drop-down menu and data table work
under Preact.

```sh
npm install
npm run build    # type-check, then build into dist/
npm run check    # drive the built page in Chromium
```

`npm run check` needs Playwright and Chromium on the machine; it starts its own
preview server on port 4173.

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
