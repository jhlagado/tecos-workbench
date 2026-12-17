# Unified LIVE test

Open [Workbench LIVE test](https://workbench.tec-os.org/live-test/).
The test library has its own cards and display settings. Keep the tab
active. Use the VDP and watch the four LCD rows for progress.

Click a display and type `LIVE TAS` or `LIVE TED` at the SYSTEM prompt.
Allow about four minutes for the listing. Press F8 to step and
Shift+Alt+R to see registers. On Mac use Option for Alt. Esc returns
from the register view. Shift+Alt+S shows the stack. F6 opens the
full inspector.

For an edit on a fresh project press Ctrl+F, type 10D for TAS or
10F for TED and press Enter. Press Ctrl+Enter, type NOP and press
Up. If LIVE asks to end the run, press Y. Press Ctrl+S and wait
for Saved COM+TBG. The browser keeps the card. Use a new starter
to begin again or export an image to keep a copy.

## Build

Use the checked Tecos distribution and LIVE_CANDIDATE base from
[live-starters.md](live-starters.md). This trial branch builds only
with VITE_WORKBENCH_LIVE=1 and VITE_WORKBENCH_PREVIEW unset.
Set LIVE_TRIAL to the editor-step checkout with the eight built
services in build/rich. The sibling tbg-verified directory supplies
TAS and TED, each with its COM and SOURCE.TBG. The build checks
their hashes. Run npm run build in app. Copy app/dist only to
live-test/ on the Pages branch.
