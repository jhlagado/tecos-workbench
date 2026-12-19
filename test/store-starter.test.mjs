// The card library's card to run (app/src/cards/store.ts), with IndexedDB and
// the starter card's build replaced by stand-ins: callers that find the
// library empty together share one starter card, so only one is added.

import { test } from "node:test";
import assert from "node:assert/strict";
import { resolve } from "node:path";
import { runInNewContext } from "node:vm";
import { ROOT, fromTecos } from "./lib/root.mjs";

const STORE = resolve(ROOT, "app/src/cards/store.ts");

const STUBS = {
  react: `export const useEffect = () => {}; export const useState = (v) => [v, () => {}];
    export const useSyncExternalStore = (_s, get) => get();`,
  "@/tecos/card": `const h = () => globalThis.__harness;
    export const STARTER_MS = 15000;
    export const starterCard = (...a) => h().starterCard(...a);
    export const blankCard = () => new Uint8Array(0);
    export const cardFromFile = (bytes) => bytes;`,
  "./db": `const h = () => globalThis.__harness.db;
    export const allCards = async () => [...h().cards];
    export const getMeta = async (key) => h().meta.get(key);
    export const setMeta = async (key, value) => void h().meta.set(key, value);
    export const saveCard = async (record) => void h().cards.push(record);`,
};

async function storeHarness(harness) {
  const { build } = fromTecos("esbuild");
  const result = await build({
    entryPoints: [STORE],
    bundle: true,
    write: false,
    format: "iife",
    globalName: "__store",
    target: "es2022",
    logLevel: "error",
    plugins: [
      {
        name: "stubs",
        setup(b) {
          b.onResolve({ filter: /.*/ }, (args) => (args.path in STUBS ? { path: args.path, namespace: "stub" } : undefined));
          b.onLoad({ filter: /.*/, namespace: "stub" }, (args) => ({ contents: STUBS[args.path], loader: "js" }));
        },
      },
    ],
  });
  const context = { __harness: harness, console, crypto, AbortSignal, Uint8Array, Promise, Error, Date, Set, Map, setTimeout, navigator: {} };
  context.globalThis = context;
  runInNewContext(`${result.outputFiles[0].text}\nthis.__store = __store;`, context);
  return context.__store;
}

test("callers that find the library empty together share one starter card, and only one is added", async () => {
  let builds = 0;
  let finish;
  const harness = {
    db: { cards: [], meta: new Map([["started", 1]]) },
    starterCard: () => {
      builds += 1;
      return new Promise((resolve) => (finish = resolve));
    },
  };
  const store = await storeHarness(harness);
  const first = store.cardToRun();
  const second = store.cardToRun();
  for (let i = 0; i < 5; i += 1) await new Promise((r) => setImmediate(r));
  assert.equal(builds, 1, "one build for both");
  finish(new Uint8Array(16));
  const [a, b] = await Promise.all([first, second]);
  assert.equal(a.id, b.id, "the same card");
  assert.equal(harness.db.cards.length, 1, "one card added");
  assert.equal((await store.cardToRun()).id, a.id, "and the next caller finds it");
  assert.equal(builds, 1);
});
