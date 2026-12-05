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

/** An IndexedDB that fails at WHERE: "open", "write", "read", or nowhere ("none", with no records). */
function failing(where) {
  const later = (f) => setTimeout(f, 0);
  const closes = { count: 0 };
  return {
    closes,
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
              later(() => (where === "read" ? ((r.error = new Error("read failed")), r.onerror?.()) : ((r.result = undefined), r.onsuccess?.())));
              return r;
            };
            const getAll = () => {
              const r = {};
              later(() => ((r.result = []), r.onsuccess?.()));
              return r;
            };
            tx.objectStore = () => ({ get, getAll, put: settle, delete: settle });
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
    await assert.rejects(db.saveCard(record, new Uint8Array(4)), /open refused|quota exceeded/, where);
  }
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
