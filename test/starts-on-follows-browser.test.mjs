// The Starts on selector shows the display Tecos's console is on. A card made
// before GLCD.SVC (STARTUP.CMD SHELL.SVC then VDP.SVC, no GLCD.SVC) chosen to
// start on the GLCD can't be: it boots as its STARTUP.CMD says, on the VDP,
// and the selector says VDP, as the next start does. On the LCD it starts on
// the LCD, and CON VDP then moves the selector with the console. A restart
// keeps the main spot where it is until the console settles.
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

const startsOn = (page) => page.getByLabel("Starts on").inputValue();
const consoleOn = (page, display) => page.waitForFunction((d) => document.querySelector("[data-console]").dataset.console === d, display, { timeout: 60_000 });

test("Starts on shows the display the console is on, for a card that can't start where it was asked, and after CON VDP", { timeout: 180_000 }, async (t) => {
  web();
  const image = await oldCard();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const url = `http://127.0.0.1:${server.address().port}/`;

  const glcd = await open(browser, url, image, "glcd", "40");
  await consoleOn(glcd.page, "vdp");
  await glcd.page.waitForFunction(() => document.querySelector("[data-testid=serial]").textContent.includes("no GLCD.SVC"), null, { timeout: 30_000 });
  await glcd.page.waitForFunction(() => document.querySelector("select[title^='The display Tecos']").value === "vdp", null, { timeout: 5_000 });
  assert.equal(await startsOn(glcd.page), "vdp", "the selector says where the console is");
  assert.equal(await glcd.page.evaluate((k) => localStorage.getItem(k), `${LIBRARY}.display`), "vdp", "and the next start goes there");
  assert.deepEqual(glcd.errors, []);
  await glcd.context.close();

  const lcd = await open(browser, url, image, "lcd", "40");
  await untilLcd(lcd.page, (lines) => isPrompt(lines.at(-1)), "the prompt on the LCD");
  await consoleOn(lcd.page, "lcd");
  assert.equal(await startsOn(lcd.page), "lcd");
  await lcd.page.getByTestId("lcd").click();
  await lcd.page.keyboard.type("con vdp\n", { delay: 40 });
  await consoleOn(lcd.page, "vdp");
  await lcd.page.waitForFunction(() => document.querySelector("select[title^='The display Tecos']").value === "vdp", null, { timeout: 5_000 });
  assert.equal(await lcd.page.evaluate(() => document.querySelector("[data-testid=main-spot]").firstElementChild.className), "screen", "the VDP in the main spot");
  assert.deepEqual(lcd.errors, []);
  await lcd.context.close();

  // From the VDP, Starts on GLCD on this card: the restart doesn't flash
  // through the displays, the main spot and the selector stay on the VDP, the
  // page says why, and the keys are the TEC-1G's with no click.
  const vdp = await open(browser, url, image, "vdp", "40");
  await consoleOn(vdp.page, "vdp");
  await vdp.page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^A:SYSTEM>\s*$/.test(l)), null, { timeout: 60_000 });
  await vdp.page.evaluate(() => {
    const spot = document.querySelector("[data-testid=main-spot]");
    globalThis.mainSeen = [spot.firstElementChild.className];
    new MutationObserver(() => globalThis.mainSeen.push(spot.firstElementChild?.className)).observe(spot, { childList: true });
  });
  await vdp.page.getByLabel("Starts on").selectOption("glcd");
  await vdp.page.getByRole("alert").filter({ hasText: "no GLCD.SVC" }).waitFor({ timeout: 30_000 });
  await vdp.page.waitForFunction(() => document.querySelector("select[title^='The display Tecos']").value === "vdp", null, { timeout: 30_000 });
  await vdp.page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^A:SYSTEM>\s*$/.test(l)), null, { timeout: 60_000 });
  await vdp.page.waitForTimeout(1000);
  assert.deepEqual(await vdp.page.evaluate(() => globalThis.mainSeen), ["screen"], "the VDP stays in the main spot through the restart");
  await vdp.page.keyboard.type("dir\n", { delay: 40 });
  await vdp.page.waitForFunction(() => globalThis.tecos.screen().some((l) => /free on A:SYSTEM/.test(l)), null, { timeout: 30_000 });
  assert.deepEqual(vdp.errors, []);
  await vdp.context.close();
});
