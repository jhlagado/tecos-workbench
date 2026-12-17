# Workbench with LIVE

Choose **New starter card** to get LIVE on Workbench, Preview or the
separate LIVE page. Each edition keeps its own library. Existing cards
keep their files. Export a backup before moving projects. Changing
displays can update STARTUP.CMD.

Type `LIVE HELLO` on SYSTEM or `LIVE GREET` to create a project.
Press E to edit, Enter to accept a line and Esc to return from the
listing. In Debug press S and wait for Saved COM+TBG. Copy both files
together. F1 gives help for the current task.

The five boot volumes include LIVE, both display drivers and SHELL.COM.
The shell starts automatically. Type `DIR /W` for a wide listing, `EXIT`
to leave the shell and `SHELL.COM` to restart it. LIVE runs from either
prompt. Changing display keeps the saved shell choice, including a bare
prompt or an explicit SHELL.SVC line on earlier cards.

SYSTEM carries HELLO. ASM has TED, TAS, LIVEX and assembly examples.
From SYSTEM type `CD C:ASM` then `C:LIVEX HELLO` to export HELLO.ASM.
BASIC has the interpreter, compiler and runtime. MON3 has the monitor
examples. GAMES has playable programs. WORK starts empty.

## Building the three editions

Run `npm run tecos` at the repository root. This builds the pinned ROM
and starter together. Tecos pins the LIVE ba2e3ba files from the public
Workbench release 0e00c61. Workbench verifies the ROM, recipe and every
file against pins.json and serves the Tecos distribution directly.
Use `node tools/tecos.mjs --check` to check an existing distribution.

Run `npm run build` with neither edition flag for the main site.
Set only VITE_WORKBENCH_LIVE=1 for the separate LIVE library or only
VITE_WORKBENCH_PREVIEW=1 for Preview. Save app/dist separately after
each build. Check build.json, all five boot volumes and empty WORK.
Keep CNAME and .nojekyll at the root.
