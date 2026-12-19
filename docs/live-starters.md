# Workbench with LIVE

Choose **New starter card** to get LIVE on Workbench, Preview or the
separate LIVE page. Each edition keeps its own library. Each power-on
brings a saved card's programs and services up to the edition's starter
card. A writable program named like a shipped one, on a volume that
ships it, is replaced, and one marked read-only is kept. Sources, the
HELLO project and files with other names stay as they are. Export a backup before moving projects. Changing displays can
update STARTUP.CMD.

Type `LIVE HELLO` on SYSTEM or `LIVE GREET` to create a project.
Press E to edit, Enter to accept a line and Esc to return from the
listing. In Debug press S and wait for Saved COM+TBG. Copy both files
together. F1 gives help for the current task.

SYSTEM, ASM and BASIC share one core: LIVE and LIVEX, both display
drivers, SHELL.COM, TAS, TED, TC, MON3.SVC and MRUN.
The shell starts automatically. Type `DIR /W` for a wide listing, `EXIT`
to leave the shell and `SHELL.COM` to restart it. LIVE runs from either
prompt. Changing display keeps the saved shell choice, including a bare
prompt or an explicit SHELL.SVC line on earlier cards.

SYSTEM carries HELLO and SAMPLE.ASM. On SYSTEM type `LIVEX HELLO` to
export HELLO.ASM. ASM has the assembly and MON-3 examples as source.
BASIC has the interpreter, compiler and runtime with the BASIC sources,
Caverns among them. The card holds no program built from its sources:
each is built on the card. WORK starts empty.

## Building the three editions

Run `npm run tecos` at the repository root. This builds the pinned ROM
and starter together. Tecos pins the LIVE ba2e3ba files from the public
Workbench release 0e00c61. Workbench verifies the ROM, recipe and every
file against pins.json and serves the Tecos distribution directly.
Use `node tools/tecos.mjs --check` to check an existing distribution.

Run `npm run build` with neither edition flag for the main site.
Set only VITE_WORKBENCH_LIVE=1 for the separate LIVE library or only
VITE_WORKBENCH_PREVIEW=1 for Preview. Save app/dist separately after
each build. Check build.json, the three boot volumes and empty WORK.
Keep CNAME and .nojekyll at the root.
