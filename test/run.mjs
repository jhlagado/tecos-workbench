// Run the suite: the build's own tests first, since they change app/dist,
// then one build that every other file shares, with browser tests in one line and
// the rest in another, so that one browser runs at a time.
import { spawn } from "node:child_process";
import { readdirSync } from "node:fs";
import { build } from "./lib/assets.mjs";

const first = "build-manifest.test.mjs";
const noBrowser = ["boards", "emulator-lifecycle", "green-console", "guest-cache-runtime", "guest-cache", "lcd", "page-keys", "persistence", "text-mode"].map((n) => `${n}.test.mjs`);
const run = (files) => new Promise((done) => spawn(process.execPath, ["--test", "--test-concurrency=1", ...files.map((f) => `test/${f}`)], { stdio: "inherit", env: { ...process.env, APP_BUILT: "1" } }).on("exit", (code) => done(code ?? 1)));
const began = Date.now();
const files = readdirSync("test").filter((f) => f.endsWith(".test.mjs") && f !== first);
const failed = await run([first]);
build();
const rest = Math.max(...await Promise.all([run(files.filter((f) => !noBrowser.includes(f))), run(noBrowser)]));
console.log(`Suite: ${Math.round((Date.now() - began) / 1000)} s of the 300 it may take`);
process.exit(failed || rest);
