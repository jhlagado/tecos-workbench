// The next start follows Tecos's console. A card made before GLCD.SVC
// (STARTUP.CMD SHELL.SVC then VDP.SVC, no GLCD.SVC) asked to start on the GLCD
// gets GLCD.SVC from the starter card and starts there, with the GLCD at the
// top of the left column. On the LCD, CON VDP 80 moves the console and the
// VDP's width, the VDP comes to the top, and a power cycle comes back on the
// VDP at 80 columns.
import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { isPrompt, untilLcd } from "./lib/lcd.mjs";
import { open, serve, LIBRARY } from "./lib/serve.mjs";
import { parseContainer, findVolume, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";

async function oldCard() {
  const image = await card();
  const v = findVolume(parseContainer(image), "A");
  const fs = new CpmVolume(volumePayload(image, v), v.g);
  fs.erase("GLCD.SVC");
  fs.write("STARTUP.CMD", Buffer.from("SHELL.SVC\r\nVDP.SVC\r\n\x1a", "latin1"));
  return image;
}

const consoleOn = (page, display) => page.waitForFunction((d) => document.querySelector("[data-console]").dataset.console === d, display, { timeout: 60_000 });
const stored = (page, key) => page.evaluate((k) => localStorage.getItem(k), `${LIBRARY}.${key}`);
const topLeft = (page) => page.evaluate(() => document.querySelector("[data-testid=glcd-spot], [data-testid=vdp-spot]").dataset.testid);
const vdpPrompt = (page) => page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^A:SYSTEM>\s*$/.test(l)), null, { timeout: 60_000 });

test("an old card starts on the GLCD as asked, and the next start follows CON VDP 80", { timeout: 180_000 }, async (t) => {
  web();
  const image = await oldCard();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const url = `http://127.0.0.1:${server.address().port}/`;

  const glcd = await open(browser, url, image, "glcd", "40");
  await consoleOn(glcd.page, "glcd");
  await glcd.page.waitForFunction(() => document.querySelector("[data-testid=serial]").textContent.includes("GLCD.SVC"), null, { timeout: 30_000 });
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
  await consoleOn(lcd.page, "vdp");
  await vdpPrompt(lcd.page);
  // 50 letters after the prompt fit on one row at 80 columns, and wrap at 40.
  await lcd.page.keyboard.type("x".repeat(50), { delay: 20 });
  await lcd.page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^A:SYSTEM>x{50}\s*$/.test(l)), null, { timeout: 30_000 });
  assert.deepEqual(lcd.errors, []);
  await lcd.context.close();
});
