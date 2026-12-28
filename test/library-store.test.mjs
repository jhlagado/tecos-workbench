// The card library's IndexedDB layer, app/src/cards/db.ts, in Node with an
// IndexedDB stand-in that fails where it is told: saving throws when the
// database won't open or a write fails, and reading tells a card with no
// saved image from a read that failed. Each test gets a fresh copy of the
// module, so no connection is shared.

import { test } from "node:test";
import assert from "node:assert/strict";
import { resolve } from "node:path";
import { runInNewContext } from "node:vm";
import { ROOT, fromTecos } from "./lib/root.mjs";

let code = null;
async function library(indexedDB) {
  if (!code) {
    const { build } = fromTecos("esbuild");
    const out = await build({
      entryPoints: [resolve(ROOT, "app/src/cards/db.ts")],
      bundle: true,
      write: false,
      format: "iife",
      globalName: "__db",
      target: "es2022",
      logLevel: "error",
    });
    code = out.outputFiles[0].text;
  }
  const context = { indexedDB, IDBKeyRange: { bound: (a, b) => ({ a, b }) }, Promise, Error, Uint8Array, ArrayBuffer, Date };
  runInNewContext(`${code}\nthis.__db = __db;`, context);
  return context.__db;
}

/** An IndexedDB that fails at WHERE: "open", "write", "read", or nowhere ("none"), with STORED as every card's record. */
function failing(where, stored) {
  const puts = [];
  const later = (f) => setTimeout(f, 0);
  const closes = { count: 0 };
  return {
    closes,
    puts,
    open() {
      const request = {};
      later(() => {
        if (where === "open") {
          request.error = new Error("open refused");
          request.onerror?.();
          return;
        }
        request.result = {
          close: () => (closes.count += 1),
          transaction() {
            const tx = { error: null };
            const settle = () =>
              later(() => {
                if (where === "write") {
                  tx.error = new Error("quota exceeded");
                  tx.onerror?.();
                } else tx.oncomplete?.();
              });
            const get = () => {
              const r = {};
              later(() => (where === "read" ? ((r.error = new Error("read failed")), r.onerror?.()) : ((r.result = stored), r.onsuccess?.())));
              return r;
            };
            const getAll = () => {
              const r = {};
              later(() => ((r.result = []), r.onsuccess?.()));
              return r;
            };
            tx.objectStore = () => ({ get, getAll, put: (value) => (puts.push(value), settle()), delete: settle });
            return tx;
          },
        };
        request.onsuccess?.();
      });
      return request;
    },
  };
}

const record = { id: "c1", name: "Test card", origin: "blank", size: 4, created: 0, lastUsed: 0, version: 1 };

test("saving a card throws when IndexedDB won't open, or a write fails", async () => {
  for (const where of ["open", "write"]) {
    const db = await library(failing(where));
    await assert.rejects(db.saveCard(record, new Uint8Array(4), null), /open refused|quota exceeded/, where);
  }
});

test("a card another tab has stored since isn't overwritten", async () => {
  const image = new Uint8Array(4);
  const mine = { ...record, saved: "a" };
  const next = { ...mine, version: 2, saved: "b" };
  for (const [stored, ...save] of [
    [{ ...next, saved: "c" }, next, image, mine], // both tabs make version 2
    [{ ...mine, saved: "c" }, next, image, mine], // version 1 saved again since it was read
    [{ ...next, version: 3, saved: "c" }, { ...next, saved: "d" }, image, next], // the other tab runs it: this run's save
    [undefined, next, image, mine], // deleted
  ]) {
    const store = failing("none", stored);
    await assert.rejects((await library(store)).saveCard(...save), /in another tab/);
    assert.equal(store.puts.length, 0, "nothing stored");
  }
  // A new card, a run's first version from a record without a stamp, and a save after the other tab's rename.
  for (const [stored, ...save] of [[undefined, mine, image, null], [record, next, image, record], [{ ...next, name: "Renamed" }, { ...next, saved: "c" }, image, next]]) {
    const store = failing("none", stored);
    await (await library(store)).saveCard(...save);
    assert.equal(store.puts.length, 2, "the image and its record");
    assert.equal(store.puts[1].name, stored?.name ?? record.name);
  }
  // A rename or an export keeps the other tab's stamp, so an old copy is still refused after it.
  const store = failing("none", { ...next, saved: "c" });
  await (await library(store)).changeCard(record.id, { name: "Renamed" });
  assert.deepEqual({ ...store.puts[0] }, { ...next, saved: "c", name: "Renamed" });
});

test("a card with no saved image says so by name, and a read that fails throws its own error", async () => {
  const empty = await library(failing("none"));
  assert.deepEqual(Array.from(await empty.allCards()), [], "an empty library lists no cards");
  await assert.rejects(empty.latestImage(record), /^Error: Test card has no saved image$/);
  const broken = await library(failing("read"));
  await assert.rejects(broken.latestImage(record), /read failed/);
});

test("a database that won't open can be tried again", async () => {
  let refuse = true;
  const healthy = failing("none");
  const db = await library({ open: (...a) => (refuse ? failing("open").open(...a) : healthy.open(...a)) });
  await assert.rejects(db.allCards(), /open refused/);
  refuse = false;
  assert.deepEqual(Array.from(await db.allCards()), []);
});
