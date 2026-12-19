// The library in Chromium when browser storage fails. While a card runs and
// its saves fail, the Emulator page keeps the card's changes, says it isn't
// saved and, after three failures, that it failed again; once storage
// works the changes are saved. A card in the library that won't read, or isn't
// a Tecos card, isn't started: the page says why and the card is left as it
// was, with no new version. The library's own layer is tested in Node in
// library-store.test.mjs. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { LIBRARY, PLANTED, open, serve } from "./lib/serve.mjs";
import { cardRecord, prompt, storedImage, type } from "./lib/workbench.mjs";

async function browse(t) {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  return { browser, url: `http://127.0.0.1:${server.address().port}/` };
}

const saving = (page) => page.getByTestId("saving").textContent();

test("the Emulator page keeps changes it couldn't save, says so, and saves them once storage works", { timeout: 120_000 }, async (t) => {
  const { browser, url } = await browse(t);
  // Count write transactions, and abort them while window.failSaves is set.
  const setup = (context) =>
    context.addInitScript(() => {
      window.failSaves = false;
      window.saveTries = 0;
      const transaction = IDBDatabase.prototype.transaction;
      IDBDatabase.prototype.transaction = function (store, mode) {
        const tx = transaction.call(this, store, mode);
        if (mode !== "readwrite") return tx;
        window.saveTries += 1;
        if (window.failSaves) setTimeout(() => tx.abort(), 0);
        return tx;
      };
    });
  const { context, page, errors, id } = await open(browser, url, await card(), "vdp", "40", { setup });
  await prompt(page);
  await page.waitForFunction(() => document.querySelector("[data-testid=saving]")?.textContent === "Saved");
  const tries = await page.evaluate(() => ((window.failSaves = true), window.saveTries));
  await type(page, "del sample.asm\n");
  await page.waitForFunction(() => document.querySelector("[data-testid=saving]").textContent === "Not saved", null, { timeout: 30_000 });
  await page.waitForFunction(() => /^The card isn't saved in this browser/.test(document.querySelector("[role=alert]")?.textContent ?? ""), null, { timeout: 30_000 });
  await page.waitForFunction((n) => window.saveTries >= n + 3, tries, { timeout: 30_000 });
  await page.waitForFunction(() => /^The card isn't saved in this browser, again: /.test(document.querySelector("[role=alert]")?.textContent ?? ""), null, { timeout: 30_000 });
  assert.equal(await saving(page), "Not saved");
  await page.evaluate(() => (window.failSaves = false));
  await page.waitForFunction(() => document.querySelector("[data-testid=saving]").textContent === "Saved", null, { timeout: 30_000 });
  const image = await storedImage(page, id);
  const v = findVolume(parseContainer(image), "A");
  assert.equal(new CpmVolume(volumePayload(image, v), v.g).find("SAMPLE.ASM"), undefined, "DEL's change saved once storage worked");
  assert.deepEqual(errors, []);
  await context.close();
});

test("a library card that won't read, or isn't a Tecos card, isn't started: the page says why and the card is left as it was", { timeout: 120_000 }, async (t) => {
  const { browser, url } = await browse(t);
  const MARK = [7, 7, 7, 1, 2, 3];
  for (const kind of ["read", "parse"]) {
    const image = kind === "read" ? await card() : Uint8Array.from(MARK);
    // The first read of a card's image fails, as a damaged store's would.
    const setup =
      kind === "read"
        ? (context) =>
            context.addInitScript(() => {
              const get = IDBObjectStore.prototype.get;
              let failed = false;
              IDBObjectStore.prototype.get = function (...a) {
                if (failed || this.name !== "versions") return get.apply(this, a);
                failed = true;
                const r = {};
                setTimeout(() => ((r.error = new Error("read failed")), r.onerror?.()), 0);
                return r;
              };
            })
        : undefined;
    const { context, page, errors } = await open(browser, url, image, "vdp", "40", { setup });
    const alert = page.getByRole("alert");
    await alert.waitFor({ timeout: 30_000 });
    assert.match(await alert.textContent(), kind === "read" ? /^The card couldn't be started: read failed/ : /^The card couldn't be started: /, kind);
    await page.getByRole("button", { name: "Put in the card used last", exact: true }).waitFor();
    await page.waitForTimeout(5_000); // Two autosave intervals.
    const record = await cardRecord(page, PLANTED.id);
    assert.equal(record.version, 1, `${kind}: no new version`);
    const first = await page.evaluate(
      ([name, id]) =>
        new Promise((ok) => {
          const r = indexedDB.open(name);
          r.onsuccess = () => {
            const get = r.result.transaction("versions").objectStore("versions").get([id, 1]);
            get.onsuccess = () => ok(Array.from(new Uint8Array(get.result.image).subarray(0, 6)));
          };
        }),
      [LIBRARY, PLANTED.id],
    );
    assert.deepEqual(first, Array.from(image.subarray(0, 6)), `${kind}: the stored card is untouched`);
    assert.equal(await page.getByTestId("emulator-card").textContent(), "Emulator: no card");
    assert.deepEqual(errors, []);
    await context.close();
  }
});
