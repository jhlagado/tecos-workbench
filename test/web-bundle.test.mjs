// The Workbench's bundle, as its build makes it, refers to no Node globals and
// holds one copy of the machine's runtime, the one Tecos installs. Its size is
// reported. Run npm run tecos before this test.

import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { APP } from "./lib/assets.mjs";

const NODE_GLOBALS = ["Buffer", "process", "global", "require", "module", "__dirname", "__filename", "setImmediate", "clearImmediate"];

test("the Workbench's bundle uses no Node globals and one runtime, and reports its size", { timeout: 300_000 }, async (t) => {
  // A build of its own with source maps, so the runtime's files can be named.
  const out = mkdtempSync(join(tmpdir(), "workbench-bundle-"));
  t.after(() => rmSync(out, { recursive: true, force: true }));
  execFileSync(process.execPath, [resolve(APP, "node_modules/vite/bin/vite.js"), "build", "--sourcemap", "--outDir", out, "--emptyOutDir", "--logLevel", "error"], { cwd: APP, stdio: "pipe" });
  const scripts = readdirSync(join(out, "assets")).filter((f) => f.endsWith(".js"));
  assert.equal(scripts.length, 1, "one script");
  const js = readFileSync(join(out, "assets", scripts[0]), "utf8");
  // A name that opens a string, as the bundler's interop helper has "module.exports", isn't a reference.
  const found = NODE_GLOBALS.filter((name) => new RegExp(`(?<![.\\w$\`'"])${name}(?![\\w$])`).test(js));
  assert.deepEqual(found, [], `the bundle refers to ${found.join(", ")}`);
  const map = JSON.parse(readFileSync(join(out, "assets", `${scripts[0]}.map`), "utf8"));
  const runtimes = new Set(map.sources.filter((s) => s.includes("debug80-runtime/")).map((s) => s.replace(/debug80-runtime\/.*/, "")));
  assert.equal(runtimes.size, 1, `one runtime: ${[...runtimes].join(", ")}`);
  assert.match([...runtimes][0], /tec-os\/node_modules\/@jhlagado\/$/, "from tec-os/");
  // The size is information, never a failure (lifted on 28 November 2026).
  t.diagnostic(`bundle: ${Buffer.byteLength(js.replace(/\n\/\/# sourceMappingURL=.*\n?$/, ""))} bytes`);
});
