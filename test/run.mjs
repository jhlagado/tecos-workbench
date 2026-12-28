// Run the suite: the build's own tests first, since they change app/dist,
// then one build that every other file shares. One file runs at a time, which
// keeps the suite under a gigabyte: each browser test holds a browser open.
import { spawn } from "node:child_process";
import { readdirSync } from "node:fs";
import { build } from "./lib/assets.mjs";

// The full suite checks the packaged Commander. Only standalone tests may substitute a candidate.
delete process.env.CMDR_TEST_BINARY;

const first = "build-manifest.test.mjs";
const run = (files) => new Promise((done) => spawn(process.execPath, ["--test", "--test-concurrency=1", ...files.map((f) => `test/${f}`)], { stdio: "inherit", env: { ...process.env, APP_BUILT: "1" } }).on("exit", (code) => done(code ?? 1)));
const began = Date.now();
const files = readdirSync("test").filter((f) => f.endsWith(".test.mjs") && f !== first);
const failed = await run([first]);
build();
const rest = await run(files);
console.log(`Suite: ${Math.round((Date.now() - began) / 1000)} s of the 300 it may take`);
process.exit(failed || rest);
