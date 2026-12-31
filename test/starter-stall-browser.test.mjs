// On a first visit a card asked for while the visit's
// starter card downloads goes in at once. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { recipe } from "./lib/assets.mjs";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { emulatorPage, go, prompt, storedImage, volumes } from "./lib/workbench.mjs";

const STALLED = "/starter/files/CMDR.COM";
const DEADLINE = 90_000;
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

test("saved and blank cards start without downloading starter programs, and the blank card mounts three empty volumes", { timeout: 180_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve({ stall: (path) => path === STALLED });
  t.after(() => (server.closeAllConnections(), server.close()));
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const { context, page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "vdp", "40");
  await prompt(page);
  assert.equal(server.stalled.length, 0);

  await go(page, "#/");
  await page.getByRole("button", { name: "New blank card", exact: true }).click();
  await page.getByRole("heading", { name: "Blank card" }).waitFor();
  const blankRoute = new URL(page.url()).hash;
  const image = await storedImage(page, blankRoute.split("/").at(-1));
  const info = parseContainer(image);
  assert.equal(info.drives, 3);
  assert.deepEqual(info.volumes.map((v) => [v.drive, v.label, v.g.name]), [
    ["A", "WORK", "G2M"], ["B", "STORE", "G2M"], ["C", "SYSTEM", "G8M"],
  ]);
  for (const v of info.volumes) {
    const fs = new CpmVolume(volumePayload(image, v), v.g);
    assert.deepEqual(fs.verify(), [], v.label);
    assert.deepEqual(fs.list(), [], v.label);
  }

  await emulatorPage(page);
  await page.getByRole("button", { name: "Change card", exact: true }).click();
  await page.getByRole("menuitem", { name: "Blank card", exact: true }).click();
  await cardIs(page, "Emulator: Blank card, running");
  await go(page, blankRoute);
  await page.getByText("A letter shows the drive a volume is on in the running machine.").waitFor();
  assert.deepEqual(await volumes(page), ["A: WORK", "B: STORE", "C: SYSTEM"]);
  assert.equal(server.stalled.length, 0);
  assert.deepEqual(errors, []);
  await context.close();
});

test("on a first visit a card asked for while the starter card downloads goes in at once, and the stalled download is given up at the deadline", { timeout: 180_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve({ stall: (path) => path === STALLED });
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
  await cardIs(page, "Emulator: Blank card, running", 15_000);
  assert.equal(await making.isVisible(), true, "running while the starter card still downloads");

  await making.waitFor({ state: "detached", timeout: DEADLINE + 5_000 });
  await givenUp(server, 1);
  // The first visit's choice gave way to the card asked for.
  await new Promise((resolve) => setTimeout(resolve, 1_000));
  assert.equal(await page.getByTestId("emulator-card").textContent(), "Emulator: Blank card, running");
  await page.getByRole("link", { name: "Cards", exact: true }).first().click();
  await page.getByText("the starter card's files took longer than 90 seconds to download").waitFor();
  assert.deepEqual(errors, []);
  await context.close();
});

test("Create starter card boots on the first try when a file takes over 15 seconds", { timeout: 60_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => (server.closeAllConnections(), server.close()));
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const { context, page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "vdp", "40");
  await prompt(page);
  await go(page, "#/");
  const requested = page.waitForRequest("**" + STALLED);
  await page.route("**" + STALLED, async (route) => {
    await new Promise((resolve) => setTimeout(resolve, 16_000));
    await route.continue();
  });
  await page.getByRole("button", { name: "Create starter card", exact: true }).click();
  await requested;
  const making = page.getByTestId("making-starter");
  await making.waitFor();
  assert.equal(await page.getByRole("button", { name: "Making starter card…" }).isDisabled(), true);
  await making.waitFor({ state: "detached" });
  await cardIs(page, `Emulator: Starter ${recipe().revision}, running`, 10_000);
  await prompt(page);
  assert.equal(server.asked.filter((path) => path === "/starter/recipe.json").length, 2);
  assert.deepEqual(errors, []);
  await context.close();
});
