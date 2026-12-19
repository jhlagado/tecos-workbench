// A starter card whose download stalls doesn't hold the emulator. One of
// its files sends its headers and a first byte and never finishes: power-on
// gives up on it after the page's deadline, boots the card with its own
// programs, says why on the serial terminal, and Change card still puts
// another card in. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { emulatorPage, go, prompt, serial } from "./lib/workbench.mjs";

test("a stalled starter download gives way after the deadline: the card boots with its own programs and Change card still works", { timeout: 180_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve({ stall: (path) => path === "/starter/files/TC.COM" });
  t.after(() => (server.closeAllConnections(), server.close()));
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const { context, page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "vdp", "40");
  await prompt(page);
  assert.match(await serial(page), /\[The Workbench couldn't build the current starter card \(it took longer than 15 seconds\), so this card's programs weren't brought up to date\. The next power-on tries again\.\]/);

  await go(page, "#/");
  await page.getByRole("button", { name: "New blank card", exact: true }).click();
  await page.getByRole("heading", { name: "Blank card" }).waitFor();
  await emulatorPage(page);
  await page.getByRole("button", { name: "Change card", exact: true }).click();
  await page.getByRole("menuitem", { name: "Blank card", exact: true }).click();
  await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]")?.textContent === "Emulator: Blank card, running", null, { timeout: 60_000 });
  assert.equal((await serial(page)).match(/took longer than 15 seconds/g)?.length, 2, "the second power-on gave up too");
  assert.deepEqual(errors, []);
  await context.close();
});
