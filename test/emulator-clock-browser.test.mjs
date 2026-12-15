import { test } from "node:test";
import assert from "node:assert/strict";
import { setTimeout as wait } from "node:timers/promises";
import { fromTecos } from "./lib/root.mjs";
import { web } from "./lib/assets.mjs";
import { serve } from "./lib/serve.mjs";
import { startOnVdp, prompt } from "./lib/workbench.mjs";

test("a suspended Workbench keeps the command line and respects Pause", { timeout: 120_000 }, async t => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  await startOnVdp(page);
  await page.goto(`http://127.0.0.1:${server.address().port}/#/emulator`);
  await prompt(page);
  await page.getByTestId("vdp").click();
  const command = text => page.waitForFunction(s => globalThis.tecos.screen().includes(s), "A:SYSTEM>" + text);
  await page.keyboard.type("DI");
  await command("DI");

  const speed = page.getByTestId("speed");
  const sample = () => speed.getAttribute("data-window");
  // Headless Chrome can report both tabs as focused. Keep the page
  // visible so background frame throttling cannot hide a running clock.
  const blur = () => page.evaluate(() => window.dispatchEvent(new Event("blur")));
  const focus = () => page.evaluate(() => window.dispatchEvent(new Event("focus")));
  await blur();
  assert.equal(await speed.textContent(), "suspended");
  const before = await sample();
  await wait(1200);
  assert.equal(await sample(), before);
  await focus();
  await page.keyboard.type("R");
  await command("DIR");

  await page.getByTestId("pause").click();
  await blur();
  await focus();
  assert.equal(await speed.textContent(), "paused");
  await page.getByTestId("pause").click();
  await page.getByTestId("vdp").click();
  await page.keyboard.type(" STARTUP.CMD");
  await page.keyboard.press("Enter");
  await page.evaluate(() => { location.hash = "#/"; });
  await speed.waitFor({ state: "detached" });

  await page.waitForFunction(() => globalThis.tecos.screen().filter(s => s.trim()).at(-1) === "A:SYSTEM>");
  await page.evaluate(() => { location.hash = "#/emulator"; });
  await speed.waitFor();
  assert.ok(await page.evaluate(() => globalThis.tecos.screen().some(line => line.startsWith("STARTUP.CMD"))));
  assert.deepEqual(errors, []);
});
