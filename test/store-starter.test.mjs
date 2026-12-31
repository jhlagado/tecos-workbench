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
    export const STARTER_MS = 90000;
    export const starterRecipe = async () => h().recipe ?? { revision: "42" };
    export const starterCard = (...a) => h().starterCard(...a);
    export const blankCard = () => new Uint8Array(0);
    export const cardFromFile = (bytes) => bytes;`,
  "./db": `const h = () => globalThis.__harness.db;
    export const allCards = async () => [...h().cards];
    export const getMeta = async (key) => h().meta.get(key);
    export const setMeta = async (key, value) => void h().meta.set(key, value);
    export const latestImage = async () => new Uint8Array(16);
    export const changeCard = async (id, patch) => Object.assign(h().cards.find(c => c.id === id), patch);
    export const saveCard = async (record) => {
      const i = h().cards.findIndex(c => c.id === record.id);
      if (i < 0) h().cards.push(record);
      else h().cards[i] = record;
    };`,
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

test("the generating recipe survives edits, runs and copies without guessing older cards' revisions", async () => {
  const old = { id: "old", name: "Starter 73", origin: "starter", version: 73, lastUsed: 1 };
  const harness = {
    db: { cards: [old], meta: new Map() },
    recipe: { revision: "73" },
    starterCard(recipe) {
      assert.equal(recipe, this.recipe);
      return new Uint8Array(16);
    },
  };
  const store = await storeHarness(harness);
  await store.cardToRun();
  const card = await store.newStarterCard();
  assert.equal(card.name, "Starter 73 2");
  assert.equal(card.version, 1);
  assert.equal(card.starterRevision, "73");
  harness.recipe = { revision: "74" };
  await store.renameCard(card.id, "Games");
  await store.changeImage(card.id, (image) => image);
  const run = await store.beginRun(card.id);
  await store.saveRun(card.id, run.version, run.image);
  store.endRun(card.id);
  const saved = harness.db.cards.find((item) => item.id === card.id);
  assert.equal(saved.name, "Games");
  assert.equal(saved.starterRevision, "73");
  assert.equal(saved.version, 3);
  assert.equal((await store.duplicateCard(card.id)).starterRevision, "73");
  assert.equal((await store.newStarterCard()).name, "Starter 74");
  assert.equal((await store.duplicateCard(old.id)).starterRevision, undefined);
  assert.equal(old.name, "Starter 73");
  assert.equal("starterRevision" in old, false);
});
