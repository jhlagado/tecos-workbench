// A damaged file entry: Download says why, in Tecos's words, and the page
// throws nothing and downloads nothing. The card is planted in the library.
// Run npm run tecos before this test.

import { test } from "node:test";
import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import pins from "../pins.json" with { type: "json" };
import assert from "node:assert/strict";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { LIBRARY, open, serve } from "./lib/serve.mjs";
import { cardPage, chooseVolume, fileRow } from "./lib/workbench.mjs";

/** Damage MON3.SVC with a block beyond SYSTEM's maximum block number, DSM. Give the card and its read error. */
async function damagedCard() {
  const image = await card();
  const v = findVolume(parseContainer(image), "SYSTEM");
  const a = new CpmVolume(volumePayload(image, v), v.g);
  const entry = a.scan().find((e) => e.name === "MON3.SVC" && e.extent === 0);
  const past = a.d.dsm + 1;
  const e = a.entry(entry.index);
  if (a.wide) [e[16], e[17]] = [past & 0xff, past >> 8];
  else e[16] = past;
  let words = null;
  try {
    a.read("MON3.SVC");
  } catch (err) {
    words = err.message;
  }
  return { image, words };
}

test("Download of a file whose entry names a block past DSM says why, and the page throws nothing", { timeout: 120_000 }, async (t) => {
  web();
  const { image, words } = await damagedCard();
  assert.match(words ?? "", /MON3\.SVC: extent 0 .* names block \d+, beyond DSM \d+/, "Tecos's read refuses it, naming the entry");
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const { context, page, errors, id } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "vdp", "80", { route: "#/cards" });
  const downloads = [];
  page.on("download", (d) => downloads.push(d.suggestedFilename()));
  await cardPage(page, id);
  await chooseVolume(page, "SYSTEM");
  await fileRow(page, "MON3.SVC").waitFor({ timeout: 60_000 });
  await page.getByRole("button", { name: "Commands for MON3.SVC", exact: true }).click();
  await page.getByRole("menuitem", { name: "Download", exact: true }).click();
  const shown = page.locator("[data-sonner-toast]").filter({ hasText: "Download of MON3.SVC failed" });
  await shown.waitFor({ timeout: 10_000 });
  assert.ok((await shown.textContent()).includes(words), `the toast gives Tecos's words: ${await shown.textContent()}`);
  assert.deepEqual(downloads, [], "nothing downloaded");
  assert.deepEqual(errors, [], "nothing thrown in the page");
  await context.close();
});

test("Card offers the pinned Tecos ROM without a card open", async (t) => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage();
  await page.addInitScript(name => localStorage.setItem(`${name}.page`, "/"), LIBRARY);
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  await page.getByRole("heading", { name: "Cards", exact: true }).waitFor();
  await page.getByRole("menubar").getByText("Card", { exact: true }).click();
  assert.equal(await page.getByRole("menuitem", { name: "Export image" }).isDisabled(), true);
  const pending = page.waitForEvent("download");
  await page.getByRole("menuitem", { name: "Download Tecos ROM (.bin)", exact: true }).click();
  const file = await pending;
  assert.equal(file.suggestedFilename(), "tecos.bin");
  const bytes = await readFile(await file.path());
  assert.equal(bytes.length, 16384);
  assert.equal(createHash("sha256").update(bytes).digest("hex"), pins.rom);
});
