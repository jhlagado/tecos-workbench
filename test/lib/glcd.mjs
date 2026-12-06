// The GLCD's text in a running Workbench page: the page gives its graphics
// RAM (globalThis.tecos.glcd), and Tecos's Machine.glcdScreen reads each
// 6 x 8 cell against the ROM's font, as Tecos's own tests do.
import { fileURLToPath } from "node:url";
import { Machine } from "../../tec-os/host/machine.mjs";
import { fontBytes } from "../../tec-os/tools/lib/font.mjs";

Machine.font ??= fontBytes(fileURLToPath(new URL("../../tec-os", import.meta.url)));
const reader = { tec1g: { state: { display: { glcdCtrl: { glcd: null } } } } };

/** The GLCD's 21 by 8 text, its blank lines dropped. */
export async function glcdScreen(page) {
  const ram = await page.evaluate(() => globalThis.tecos?.glcd?.() ?? []);
  if (!ram.length) return [];
  reader.tec1g.state.display.glcdCtrl.glcd = Uint8Array.from(ram);
  return Machine.prototype.glcdScreen.call(reader).filter((line) => line.trim());
}

/** Wait until TEST holds for the GLCD's lines; WHAT names it in the error. */
export async function untilGlcd(page, test, what, timeout = 60_000) {
  const end = Date.now() + timeout;
  for (;;) {
    const lines = await glcdScreen(page);
    if (test(lines)) return lines;
    if (Date.now() > end) throw new Error(`the GLCD, waiting for ${what}:\n${lines.join("\n")}`);
    await new Promise((resolve) => setTimeout(resolve, 150));
  }
}
