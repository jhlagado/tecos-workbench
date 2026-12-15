# Workbench with LIVE

Choose **New starter card** to get LIVE on Workbench, Preview or the
separate LIVE page. Each edition keeps its own library. Existing cards
keep their files. Export a backup before moving projects. Changing
displays can update STARTUP.CMD.

Type `LIVE HELLO` on SYSTEM or `LIVE GREET` to create a project.
Press E to edit, Enter to accept a line and Esc to return from the
listing. In Debug press S and wait for Saved COM+TBG. Copy both files
together. F1 gives help for the current task.

The five boot volumes include LIVE, both display drivers and SHELL.
Type `SHELL.SVC` for file commands and `UNLOAD` to leave the shell.
New cards boot without SHELL. Changing displays preserves an explicit
SHELL.SVC startup command. Older cards keep their startup policy.

SYSTEM carries HELLO. ASM has TED, TAS, LIVEX and assembly examples.
From SYSTEM type `CD C:ASM` then `C:LIVEX HELLO` to export HELLO.ASM.
BASIC has the interpreter, compiler and runtime. MON3 has the monitor
examples. GAMES has playable programs. WORK starts empty.

## Building the three editions

Check the pinned Tecos 91be96d distribution with
`node tools/tecos.mjs --check`. Keep the ROM, symbols, notices and
profile together. Build LIVE ba2e3ba with the same Tecos and TAS
using `node tools/live.mjs --candidate` in tecos-live. Set
LIVE_CANDIDATE to the absolute path of its build/candidate directory.
Workbench verifies the recipe and the files it uses.

Run `npm run build` with neither edition flag for the main site.
Set only VITE_WORKBENCH_LIVE=1 for the separate LIVE library or only
VITE_WORKBENCH_PREVIEW=1 for Preview. Save app/dist separately after
each build. Check build.json, all five boot volumes and empty WORK.
Keep CNAME and .nojekyll at the root.
