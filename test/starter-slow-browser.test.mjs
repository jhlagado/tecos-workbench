// The starter card over a slow connection. Every request waits a tenth of a
// second, and the page's own code still builds the card, byte for byte the
// one Tecos built, within the time it allows, asking for each file once.
// Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { recipe, web } from "./lib/page.mjs";
import { ROOT, fromTecos } from "./lib/root.mjs";
import { serve } from "./lib/serve.mjs";

const DELAY = 100;

/** app/src/tecos/card.ts as a script that leaves its exports on starterCode. */
async function cardCode() {
  const tecos = resolve(ROOT, "tec-os");
  const { outputFiles } = await fromTecos("esbuild").build({
    entryPoints: [resolve(ROOT, "app/src/tecos/card.ts")],
    bundle: true, write: false, format: "iife", globalName: "starterCode", target: "es2022", logLevel: "error",
    alias: { "@tecos": tecos, "@core": resolve(ROOT, "src") },
  });
  return outputFiles[0].text;
}

test("with 100 ms added to every request the page builds the starter card within its deadline, from one request for each file", { timeout: 120_000 }, async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve({ delay: DELAY });
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage();
  await page.goto(`http://127.0.0.1:${server.address().port}/__test_setup__`);
  await page.addScriptTag({ content: await cardCode() });
  server.asked.length = 0;
  const got = await page.evaluate(async () => {
    const { STARTER_MS, starterCard } = globalThis.starterCode;
    const from = performance.now();
    const image = await starterCard(undefined, AbortSignal.timeout(STARTER_MS));
    const ms = Math.round(performance.now() - from);
    const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", image));
    return { ms, deadline: STARTER_MS, bytes: image.length, sha256: Array.from(digest, (b) => b.toString(16).padStart(2, "0")).join("") };
  });
  const files = recipe().components.flatMap((c) => c.files);
  const urls = [...new Set(files.map((f) => f.url))];
  const sizes = new Map(files.map((f) => [f.url, f.bytes]));
  t.diagnostic(JSON.stringify({ ...got, entries: files.length, requests: server.asked.length, download: urls.reduce((n, u) => n + sizes.get(u), 0) }));
  assert.deepEqual(server.asked.toSorted(), ["recipe.json", ...urls].map((u) => `/starter/${u}`).sort());
  assert.ok(got.ms > DELAY * 2 && got.ms < got.deadline, `${got.ms} ms`);
  assert.equal(got.sha256, createHash("sha256").update(readFileSync(resolve(ROOT, "tec-os/dist/starter.img"))).digest("hex"));
});
