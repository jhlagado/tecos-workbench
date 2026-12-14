# Workbench with LIVE

Choose a new starter card to get LIVE. Existing cards keep their files
when powered on. As before, the display selection can update STARTUP.CMD.
Export an old card before copying projects. Keep related project files
together. The example uses HELLO and the blank route uses GREET.

Start with the matching Tecos 91be96d distribution and the LIVE
0a16916 standard rehearsal in its dist directory for the underlying
machine check. Keep the ROM, symbols, notices and profile together.
The build checks that distribution with `node tools/tecos.mjs --check`.

Build LIVE f287406 with Tecos 91be96d and TAS f3c4001 using
`node tools/live.mjs --test --standard`. Set LIVE_STANDARD to the
absolute path of its build/standard directory. The Workbench build
verifies the complete replacement recipe and each referenced file.

Run `npm run build` for the main site. For the separate LIVE library
set VITE_WORKBENCH_LIVE=1. For Preview set VITE_WORKBENCH_PREVIEW=1
instead. Set LIVE_CANDIDATE to build/candidate from LIVE f7b9577
(absolute path) and PREVIEW_FILES to preview/starter/files from
Pages 37a0c5f. Preview retains its TAS and TEAX.

On a fresh Preview card the ROM prompt runs without SHELL. Type
`SHELL.SVC` to load it and `UNLOAD` to return to the prompt.
Preview recognises the independent supervisor by its file hash
and preserves an explicit SHELL.SVC startup command when changing
displays. Earlier cards keep the previous startup policy. Leave the other edition
flag unset. Save each app/dist separately before building the next.

The main and LIVE editions produce the same starter image. Each
edition has its own storage. Check build.json, all five system volumes
and empty WORK before publishing. Keep CNAME and .nojekyll at the root.

## Preview volumes

Each boot volume has LIVE, its blank GREET route, F1 help, both display
drivers and optional SHELL. SYSTEM adds the HELLO example. Select ASM
for TED, TAS, TEAX and the assembly examples, BASIC for the interpreter,
compiler and runtime, MON3 for the monitor examples and GAMES for the
playable programs. WORK starts empty. Fresh starters use this layout.
Existing cards keep their files.

On fresh Preview cards Workbench marks TEA.SVC, TBUG.SVC, TBUG.HLP
and BAZC.RTL as CP/M system files. The ROM directory omits them.
The card manager shows SYS beside each one. Preserve them when
copying the tools. The project files stay visible.
