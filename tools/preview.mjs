#!/usr/bin/env node
// Build the Workbench Preview from any Tecos commit, branch or tag, without
// the checks a pin of the Workbench takes:
//
//   node tools/preview.mjs <tecos-ref> [--out DIR]
//
// It works in a worktree of its own beside this repository
// (../tecos-workbench-preview), so this checkout and its pin are untouched:
// the worktree is reset to this repository's HEAD, its tec-os is moved to
// TECOS-REF and built, pins.json is rewritten to what that build made, the
// guest profile is rebound to its ROM, and the result is committed there,
// locally, as the build's checks ask. Then the page is built with
// VITE_WORKBENCH_PREVIEW=1, which keeps a card library of its own and says it
// is the Preview, into DIR (by default ../tecos-workbench-preview-dist).
// Publish DIR as preview/ on gh-pages; the tests follow on their own time.

import { execFileSync, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { cpSync, existsSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { basename, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { cardFiles } from "./tecos.mjs";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const WORK = resolve(ROOT, "..", "tecos-workbench-preview");
const args = process.argv.slice(2);
const ref = args.find((a, i) => !a.startsWith("--") && args[i - 1] !== "--out");
const outAt = args.indexOf("--out");
const OUT = outAt >= 0 ? resolve(args[outAt + 1]) : resolve(ROOT, "..", "tecos-workbench-preview-dist");
if (!ref) {
  console.error("usage: node tools/preview.mjs <tecos-ref> [--out DIR]");
  process.exit(2);
}

const sha = (bytes) => createHash("sha256").update(bytes).digest("hex");
const git = (dir, ...a) => execFileSync("git", ["-C", dir, ...a], { encoding: "utf8", stdio: ["ignore", "pipe", "inherit"] }).trimEnd();
const run = (cwd, cmd, a, env = {}) => execFileSync(cmd, a, { cwd, stdio: "inherit", env: { ...process.env, ...env } });
const step = (text) => console.log(`\npreview: ${text}`);

// The worktree, at this repository's HEAD.
const head = git(ROOT, "rev-parse", "HEAD");
if (!existsSync(WORK)) {
  step(`making the worktree ${WORK}`);
  git(ROOT, "worktree", "add", "--detach", WORK, head);
} else {
  git(WORK, "reset", "-q", "--hard", head);
}
git(WORK, "submodule", "update", "--init", "--force", "-q", "tec-os");
const TECOS = resolve(WORK, "tec-os");

// Tecos at REF, from the submodule's own remote.
step(`Tecos at ${ref}`);
git(TECOS, "fetch", "-q", "origin", ref);
git(TECOS, "checkout", "-q", "--detach", "FETCH_HEAD");
const tecos = git(TECOS, "rev-parse", "HEAD");
console.log(`Tecos ${tecos}: ${git(TECOS, "log", "-1", "--format=%s")}`);

// The programs from other repositories: what this checkout has already, then
// whatever Tecos at REF pins that isn't there. The .git-* clones stay behind:
// their packs are read-only, so a second copy over them fails, and the
// refresh below fetches what it needs.
const inputs = resolve(ROOT, "tec-os", ".inputs");
const files = (src) => !basename(src).startsWith(".git-");
if (existsSync(inputs)) cpSync(inputs, resolve(TECOS, ".inputs"), { recursive: true, filter: files });

// Build Tecos. tools/tecos.mjs builds, then checks against pins.json, which
// can't match yet: that refusal is expected, any other failure isn't.
step("building Tecos");
run(TECOS, "npm", ["ci"]);
run(TECOS, "npm", ["run", "inputs", "--", "--refresh"]);
// It says so on either stream, so both are read.
const tecosRun = spawnSync(process.execPath, ["tools/tecos.mjs"], { cwd: WORK, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
const report = `${tecosRun.stdout ?? ""}${tecosRun.stderr ?? ""}`;
if (tecosRun.status !== 0 && !report.includes("Tecos doesn't match pins.json")) {
  console.error(report);
  throw new Error("Tecos didn't build");
}

// A file the build writes that REF has out of date, a generated document,
// isn't the Preview's to fix: it is named and put back.
const stale = git(TECOS, "diff", "--name-only");
if (stale) {
  console.log(`preview: the build rewrote ${stale.split("\n").join(", ")}, out of date at ${ref}; putting it back`);
  git(TECOS, "checkout", "-q", "--", ".");
}

// pins.json to what this Tecos made.
step("pinning the preview's Tecos");
const dist = resolve(TECOS, "dist");
const pins = JSON.parse(readFileSync(resolve(WORK, "pins.json"), "utf8"));
pins.rom = sha(readFileSync(resolve(dist, "tecos.rom")));
pins.recipe = report.match(/its canonical SHA-256 is ([0-9a-f]{64})/)?.[1] ?? pins.recipe;
pins.files = Object.fromEntries(cardFiles(resolve(dist, "files")).map((name) => [name, sha(readFileSync(resolve(dist, "files", name)))]));
writeFileSync(resolve(WORK, "pins.json"), `${JSON.stringify(pins, null, 2)}\n`);
const commit = (message) => {
  git(WORK, "add", "-A", "pins.json", "tec-os", "src/guest-profile.json");
  git(WORK, "commit", "-q", "--allow-empty", "-m", message);
};
commit(`Preview: Tecos ${tecos.slice(0, 7)}`);
run(WORK, process.execPath, ["tools/tecos.mjs", "--check"]);

// The guest profile, bound to this ROM.
step("binding the guest profile to the preview's ROM");
run(WORK, process.execPath, ["tools/guest-profile.mjs", "--rebind"]);
git(WORK, "add", "src/guest-profile.json");
git(WORK, "commit", "-q", "--amend", "--no-edit", "--allow-empty");

// The page, as the Preview.
step(`building the page into ${OUT}`);
const modules = resolve(WORK, "app", "node_modules");
if (!existsSync(modules)) symlinkSync(resolve(ROOT, "app", "node_modules"), modules, "dir");
// The link is the worktree's own, not a change to its tree.
const exclude = resolve(git(WORK, "rev-parse", "--git-common-dir"), "info", "exclude");
const excluded = existsSync(exclude) ? readFileSync(exclude, "utf8") : "";
if (!excluded.split("\n").includes("/app/node_modules")) writeFileSync(exclude, `${excluded}${excluded && !excluded.endsWith("\n") ? "\n" : ""}/app/node_modules\n`);
run(resolve(WORK, "app"), "npx", ["vite", "build", "--outDir", OUT, "--emptyOutDir"], { VITE_WORKBENCH_PREVIEW: "1" });
const built = JSON.parse(readFileSync(resolve(OUT, "build.json"), "utf8"));
console.log(`\npreview: ${OUT} holds the Workbench Preview, Workbench ${head.slice(0, 7)} with Tecos ${built.tecos.commit.slice(0, 7)}`);
