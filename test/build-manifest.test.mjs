// The Workbench's build names what it was built from: app/dist/build.json
// records both full commits, whether each tree was clean, and every file's
// hash, and the page says which commits it holds. A build whose input check
// fails leaves no record, and a build from a changed tree says so. Run npm
// run tecos before this test.

import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { ROOT } from "./lib/root.mjs";
import { DIST, build } from "./lib/assets.mjs";
import { buildLabel, outputHashes } from "../app/tecos-assets.mjs";

const RECORD = resolve(DIST, "build.json");
const git = (dir, ...args) => execFileSync("git", ["-C", dir, ...args], { encoding: "utf8" }).trim();
const state = (dir) => ({ commit: git(dir, "rev-parse", "HEAD"), clean: git(dir, "status", "--porcelain") === "" });
const label = () => readFileSync(resolve(DIST, "index.html"), "utf8").match(/<p class="build" data-testid="build">([^<]*)<\/p>/)?.[1];

test("a build records both commits, whether each tree was clean, and every file's hash, and the page names both commits", { timeout: 300_000 }, () => {
  build();
  const record = JSON.parse(readFileSync(RECORD, "utf8"));
  assert.equal(record.format, "tecos-workbench-build-v1");
  assert.equal(Object.hasOwn(record, "live"), false, "LIVE ships in the Tecos tree");
  assert.deepEqual(record.workbench, state(ROOT));
  assert.deepEqual(record.tecos, state(resolve(ROOT, "tec-os")));
  assert.deepEqual(record.files, outputHashes(DIST), "every file beside it, and no other");
  assert.ok(record.files["index.html"] && record.files["starter/recipe.json"] && record.files["roms/tecos.rom"]);
  const rom = createHash("sha256").update(readFileSync(resolve(ROOT, "tec-os/dist/tecos.rom"))).digest("hex");
  assert.equal(record.files["roms/tecos.bin"], rom, "Programmer download");
  assert.equal(record.files["roms/tecos.rom"], rom, "Tecos's ROM");
  assert.equal(label(), buildLabel(record));
  assert.match(label(), /^Built from tecos-workbench [0-9a-f]{7}( with changes)? and tec-os [0-9a-f]{7}( with changes)?\.$/);
});

test("a build whose input check fails leaves no record from before it", { timeout: 300_000 }, (t) => {
  t.after(() => build());
  build();
  assert.ok(existsSync(RECORD));
  const recipe = resolve(ROOT, "tec-os/dist/starter.recipe.json");
  const kept = readFileSync(recipe);
  const changed = JSON.parse(kept.toString("utf8"));
  changed.volumes.push({ geometry: "G2M", label: "EXTRA" });
  writeFileSync(recipe, JSON.stringify(changed));
  try {
    assert.throws(build);
  } finally {
    writeFileSync(recipe, kept);
  }
  assert.equal(existsSync(RECORD), false);
});

test("a build from a changed tree is recorded as changed, and the page says so", { timeout: 300_000 }, (t) => {
  t.after(() => build());
  const stray = resolve(ROOT, "workbench-stray.txt");
  writeFileSync(stray, "not committed\n");
  try {
    build();
  } finally {
    unlinkSync(stray);
  }
  const record = JSON.parse(readFileSync(RECORD, "utf8"));
  assert.equal(record.workbench.clean, false);
  assert.match(label(), /^Built from tecos-workbench [0-9a-f]{7} with changes and tec-os/);
});
