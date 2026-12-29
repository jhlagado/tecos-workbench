// Run the suite: the build's own tests first, since they change app/dist,
// then one build that every other file shares. Selected Node files run in
// pairs. Browser and card emulation tests run serially to limit peak memory.
import { spawn } from "node:child_process";
import { readdirSync } from "node:fs";
import { build } from "./lib/assets.mjs";

// The full suite checks the packaged Commander. Only standalone tests may substitute a candidate.
delete process.env.CMDR_TEST_BINARY;

const first = "build-manifest.test.mjs";
const run = (files, concurrency = 1) =>
  new Promise((done, reject) =>
    spawn(process.execPath, ["--test", `--test-concurrency=${concurrency}`, ...files.map((f) => `test/${f}`)], {
      stdio: "inherit",
      env: { ...process.env, APP_BUILT: "1" },
    }).on("error", reject).on("exit", (code) => done(code ?? 1)),
  );

// New tests run serially until their memory use is known.
const parallel = new Set([
  "ctrl-letters", "emulator-lifecycle",
  "font-notices", "green-console", "guest-cache-runtime", "guest-cache",
  "held-key", "lcd", "library-store", "page-keys", "persistence",
  "store-starter", "text-mode",
].map(name => name + ".test.mjs"));

const began = Date.now();
const files = readdirSync("test").filter((f) => f.endsWith(".test.mjs") && f !== first);
const failed = await run([first]);
build();

const pairs = files.filter((f) => parallel.has(f));
const serial = files.filter((f) => !parallel.has(f));
const pairedResult = pairs.length ? await run(pairs, 2) : 0;
const serialResult = serial.length ? await run(serial) : 0;

console.log(`Suite: ${Math.round((Date.now() - began) / 1000)} s of the 300 it may take`);
process.exit(failed || pairedResult || serialResult);
