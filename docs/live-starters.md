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
instead and point PREVIEW_FILES to preview/starter/files from Pages
5c256d9. Preview retains its TAS and TEAX. Leave the other edition
flag unset. Save each app/dist separately before building the next.

The main and LIVE editions produce the same starter image. Each
edition has its own storage. Check build.json, all five system volumes
and empty WORK before publishing. Keep CNAME and .nojekyll at the root.
