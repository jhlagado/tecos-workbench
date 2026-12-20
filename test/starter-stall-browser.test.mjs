// A starter card whose download stalls doesn't hold the emulator, and the
// stalled request is given up at the page's deadline. One of its files sends
// its headers and a first byte and never finishes. At power-on the card boots
// with its own programs, the serial terminal says why, and Change card still
// puts another card in. On a first visit a card asked for while the visit's
// starter card downloads goes in at once. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { emulatorPage, go, prompt, serial } from "./lib/workbench.mjs";

const STALLED = "/starter/files/CMDR.COM";
const DEADLINE = 15_000;
const cardIs = (page, text, timeout = 60_000) =>
  page.waitForFunction((t) => document.querySelector("[data-testid=emulator-card]")?.textContent === t, text, { timeout });

/** Wait until the first COUNT stalled requests are closed, and check each closed by the deadline. */
async function givenUp(server, count) {
  const end = Date.now() + 5_000;
  while (!(server.stalled.length >= count && server.stalled.slice(0, count).every((r) => r.closed))) {
    if (Date.now() > end) assert.fail(`stalled requests not given up: ${JSON.stringify(server.stalled)}`);
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  for (const r of server.stalled.slice(0, count)) assert.ok(r.closed - r.opened <= DEADLINE + 2_000, `${r.path} closed ${r.closed - r.opened} ms after it opened`);
}

test("a stalled starter download gives way after the deadline: the request is given up, the card boots with its own programs and Change card still works", { timeout: 180_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve({ stall: (path) => path === STALLED });
  t.after(() => (server.closeAllConnections(), server.close()));
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const { context, page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "vdp", "40");
  await prompt(page);
  assert.match(await serial(page), /\[The Workbench couldn't build the current starter card \(it took longer than 15 seconds\), so this card's programs weren't brought up to date\. The next power-on tries again\.\]/);
  await givenUp(server, 1);

  await go(page, "#/");
  await page.getByRole("button", { name: "New blank card", exact: true }).click();
  await page.getByRole("heading", { name: "Blank card" }).waitFor();
  await emulatorPage(page);
  await page.getByRole("button", { name: "Change card", exact: true }).click();
  await page.getByRole("menuitem", { name: "Blank card", exact: true }).click();
  await cardIs(page, "Emulator: Blank card, running");
  assert.equal((await serial(page)).match(/took longer than 15 seconds/g)?.length, 2, "the second power-on gave up too");
  await givenUp(server, 2);
  assert.deepEqual(errors, []);
  await context.close();
});

test("on a first visit a card asked for while the starter card downloads goes in at once, and the stalled download is given up at the deadline", { timeout: 180_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  // Only the first visit's own build stalls: the emulator's build for the card asked for gets its files.
  let requests = 0;
  const server = await serve({ stall: (path) => path === STALLED && requests++ === 0 });
  t.after(() => (server.closeAllConnections(), server.close()));
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const context = await browser.newContext();
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  const making = page.getByTestId("making-starter");
  await making.waitFor();

  await page.getByRole("menuitem", { name: "Card", exact: true }).click();
  await page.getByRole("menuitem", { name: "New blank card", exact: true }).click();
  await page.getByRole("heading", { name: "Blank card" }).waitFor();
  await page.getByRole("button", { name: "Run in emulator", exact: true }).click();
  await cardIs(page, "Emulator: Blank card, running", DEADLINE);
  assert.equal(await making.isVisible(), true, "running while the starter card still downloads");

  await making.waitFor({ state: "detached", timeout: DEADLINE + 5_000 });
  await givenUp(server, 1);
  // The first visit's choice gave way to the card asked for.
  await new Promise((resolve) => setTimeout(resolve, 1_000));
  assert.equal(await page.getByTestId("emulator-card").textContent(), "Emulator: Blank card, running");
  await page.getByRole("link", { name: "Cards", exact: true }).first().click();
  await page.getByText("the starter card's files took longer than 15 seconds to download").waitFor();
  assert.deepEqual(errors, []);
  await context.close();
});
