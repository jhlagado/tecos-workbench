# Workbench with LIVE

LIVE is on every starter card, and Workbench has one page for all of
the programs. Preview keeps a library of its own. Each power-on brings
a saved card's programs and services up to the page's starter card. A writable program named like a shipped one, on a volume that
ships it, is replaced, and one marked read-only is kept. The card updates TAS and LIVE together on each volume.
Only an untouched, writable HELLO example gets the new companion.
Export a backup and rebuild older projects from source with TAS.
Changing displays can update STARTUP.CMD.

On A:SYSTEM, type `LIVE HELLO`. Watch the LCD and allow about 20 seconds.
Press F8 to step, E to edit and Enter to start changing a line. Use Up
or Down to commit it. Press Esc to return to Debug, then S and wait
for “Project saved”. Copy both files together. F1 opens help.

LIVE reads TBG4. Run `TAS SAMPLE` then `LIVE SAMPLE` to open a program
assembled on the card. It has been tested in the emulator only. Back up
a project before experimenting, especially before keeping data changed
by a running program.

SYSTEM, ASM and BASIC share one core: LIVE and LIVEX, both display
drivers, SHELL.COM, TAS, TED, CMDR and MON3.SVC.
The shell starts automatically. Type `DIR /W` for a wide listing, `EXIT`
to leave the shell and `SHELL.COM` to restart it. LIVE runs from either
prompt. Changing display keeps the saved shell choice, including a bare
prompt.

SYSTEM carries HELLO and SAMPLE.ASM. On SYSTEM type `LIVEX HELLO` to
export HELLO.ASM. ASM has the assembly and MON-3 examples as source.
BASIC has the interpreter, compiler and runtime with the BASIC sources,
Caverns among them. The card holds no program built from its sources:
each is built on the card. CMDR, TED and TAS hold the source of those
three programs and no program. WORK starts empty.

## Building the page

Run `npm run tecos` at the repository root. This builds the pinned ROM
and starter together, LIVE and the other programs from their sources in
Tecos. Workbench verifies the ROM, recipe and every
file against pins.json and serves the Tecos distribution directly.
Use `node tools/tecos.mjs --check` to check an existing distribution.

Run `npm run build` for the site, or set VITE_WORKBENCH_PREVIEW=1 for
Preview. The site's `live/` address forwards to its one page. Check build.json, the three boot volumes, the CMDR, TED and
TAS source volumes and empty WORK.
Keep CNAME and .nojekyll at the root.
