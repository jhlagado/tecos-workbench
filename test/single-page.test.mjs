// The Workbench needs nothing but its own site: with every request to
// anywhere else refused, a first visit to the Emulator page boots the starter
// card to A:WORK> on the LCD, its first display, and the page names the
// commits it was built from. Run
// npm run tecos before this test.

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { DIST, web } from "./lib/assets.mjs";
import { fromTecos } from "./lib/root.mjs";
import { isPrompt, untilLcd } from "./lib/lcd.mjs";
import { serve } from "./lib/serve.mjs";
import { buildLabel } from "../app/tecos-assets.mjs";

test("the Workbench boots to A> on the LCD with no request but to its own site, and names both commits", { timeout: 120_000 }, async (t) => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const { chromium } = fromTecos("playwright");
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const origin = `http://127.0.0.1:${server.address().port}`;
  const context = await browser.newContext();
  const refused = [];
  await context.route("**/*", (route) => (new URL(route.request().url()).origin === origin ? route.continue() : (refused.push(route.request().url()), route.abort())));
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(`${origin}/#/emulator`);
  await untilLcd(page, (lines) => isPrompt(lines.at(-1)), "the prompt on the LCD");
  await page.waitForFunction(() => document.querySelector("[data-console]").dataset.console === "lcd", null, { timeout: 60_000 });
  assert.ok(await page.getByTestId("lcd").isVisible(), "the LCD is the first display");
  assert.equal(await page.getByTestId("vdp").isVisible(), false, "the VDP is folded away");
  const record = JSON.parse(readFileSync(resolve(DIST, "build.json"), "utf8"));
  assert.equal(await page.getByTestId("build").textContent(), buildLabel(record));
  assert.deepEqual(refused, [], "no request left the site");
  assert.deepEqual(errors, []);
  await context.close();
});
