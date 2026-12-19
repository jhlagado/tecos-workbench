// The next start follows Tecos's console. A card that lost GLCD.SVC, asked
// to start on the GLCD, gets GLCD.SVC back from the starter card at power-on
// and starts there, with the GLCD at the top of the left column. On the LCD, CON VDP 80 moves the console and the
// VDP's width, the VDP comes to the top, and a power cycle comes back on the
// VDP at 80 columns.
import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { untilGlcd } from "./lib/glcd.mjs";
import { isPrompt, untilLcd } from "./lib/lcd.mjs";
import { open, serve, LIBRARY } from "./lib/serve.mjs";
import { parseContainer, findVolume, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";

async function withoutGlcd() {
  const image = await card();
  const v = findVolume(parseContainer(image), "A");
  new CpmVolume(volumePayload(image, v), v.g).erase("GLCD.SVC");
  return image;
}

const consoleOn = (page, display) => page.waitForFunction((d) => document.querySelector("[data-console]").dataset.console === d, display, { timeout: 60_000 });
const stored = (page, key) => page.evaluate((k) => localStorage.getItem(k), `${LIBRARY}.${key}`);
const topLeft = (page) => page.evaluate(() => document.querySelector("[data-testid=glcd-spot], [data-testid=vdp-spot]").dataset.testid);
const vdpPrompt = (page) => page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^A:SYSTEM>\s*$/.test(l)), null, { timeout: 60_000 });

test("a card without GLCD.SVC starts on the GLCD as asked, and the next start follows CON VDP 80", { timeout: 180_000 }, async (t) => {
  web();
  const image = await withoutGlcd();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const url = `http://127.0.0.1:${server.address().port}/`;

  const glcd = await open(browser, url, image, "glcd", "40");
  await consoleOn(glcd.page, "glcd");
  // GLCD.SVC is back on the card and Tecos's prompt is on the GLCD, with nothing to report.
  await untilGlcd(glcd.page, (lines) => isPrompt(lines.at(-1)?.trimEnd()), "the prompt on the GLCD");
  assert.equal(await glcd.page.getByTestId("serial").textContent(), "\n[power on]\n");
  assert.equal(await stored(glcd.page, "display"), "glcd");
  assert.equal(await topLeft(glcd.page), "glcd-spot", "the GLCD at the top of the left column");
  assert.deepEqual(glcd.errors, []);
  await glcd.context.close();

  const lcd = await open(browser, url, image, "lcd", "40");
  await untilLcd(lcd.page, (lines) => isPrompt(lines.at(-1)), "the prompt on the LCD");
  await consoleOn(lcd.page, "lcd");
  await lcd.page.getByTestId("lcd").click();
  await lcd.page.keyboard.type("con vdp 80\n", { delay: 40 });
  await consoleOn(lcd.page, "vdp");
  await vdpPrompt(lcd.page);
  await lcd.page.waitForFunction((k) => localStorage.getItem(k) === "80", `${LIBRARY}.width`, { timeout: 5_000 });
  assert.equal(await stored(lcd.page, "display"), "vdp", "the next start on the VDP");
  assert.equal(await topLeft(lcd.page), "vdp-spot");
  assert.equal(JSON.parse(await stored(lcd.page, "panes")).vdp, true, "the VDP's pane open");

  await lcd.page.getByRole("button", { name: "Power cycle", exact: true }).click();
  // The prompt to wait for is the new machine's: the old one's stays on the screen until it starts.
  await lcd.page.waitForFunction(() => document.querySelector("[data-testid=serial]").textContent.split("[power on]").length === 3, null, { timeout: 30_000 });
  await consoleOn(lcd.page, "vdp");
  await vdpPrompt(lcd.page);
  // 50 letters after the prompt fit on one row at 80 columns, and wrap at 40.
  await lcd.page.keyboard.type("x".repeat(50), { delay: 20 });
  await lcd.page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^A:SYSTEM>x{50}\s*$/.test(l)), null, { timeout: 30_000 });
  assert.deepEqual(lcd.errors, []);
  await lcd.context.close();
});
