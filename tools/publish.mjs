// Publish the committed Workbench: build it, stage gh-pages, compare the
// staged tree with the build, push, compare every public file, then check
// that the published files create a starter card and start TBUG on it.
// --check only compares the public site with a build of this commit.
// The previous build's hashed assets stay for one release, since a browser
// may hold its page for ten minutes after the new one is up.

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { cpSync, existsSync, mkdtempSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const root = resolve(import.meta.dirname, "..");
const SITE = "https://workbench.tec-os.org/";
const KEEP = new Set([".git", "CNAME", ".nojekyll"]);
const checkOnly = process.argv.includes("--check");

const git = (cwd, ...args) => execFileSync("git", args, { cwd, encoding: "utf8" }).trim();
const sha = (bytes) => createHash("sha256").update(bytes).digest("hex");
const list = (dir) =>
  readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter((e) => e.isFile())
    .map((e) => join(e.parentPath, e.name).slice(dir.length + 1));

const work = mkdtempSync(join(tmpdir(), "workbench-"));
const site = join(work, "site");
const pages = join(work, "pages");

/** Names of the public files whose bytes differ from the build's. */
async function differences(names) {
  const queue = [...names];
  const bad = [];
  await Promise.all(
    Array.from({ length: 12 }, async () => {
      for (let name; (name = queue.pop()); ) {
        const url = `${SITE}${name.split("/").map(encodeURIComponent).join("/")}?v=${Date.now()}`;
        try {
          const response = await fetch(url, { signal: AbortSignal.timeout(20_000) });
          const same = response.ok && sha(Buffer.from(await response.arrayBuffer())) === sha(readFileSync(join(site, name)));
          if (!same) bad.push(name);
        } catch {
          bad.push(name);
        }
      }
    }),
  );
  return bad.sort();
}

try {
  if (git(root, "status", "--porcelain", "--untracked-files=no")) throw new Error("commit the tracked changes first");
  execFileSync("npx", ["vite", "build", "--outDir", site, "--emptyOutDir", "--logLevel", "error"], {
    cwd: join(root, "app"),
    stdio: "inherit",
    env: { ...process.env, NODE_OPTIONS: "--max-old-space-size=700" },
  });
  const names = list(site);
  const build = JSON.parse(readFileSync(join(site, "build.json"), "utf8"));
  if (!build.workbench.clean || !build.tecos.clean) throw new Error("the build came from a changed tree");
  const commit = build.workbench.commit.slice(0, 7);

  if (!checkOnly) {
    git(root, "fetch", "-q", "origin");
    if (git(root, "rev-parse", "HEAD") !== git(root, "rev-parse", "origin/main")) throw new Error("push main first");
    git(root, "worktree", "add", "-q", "--detach", pages, "origin/gh-pages");
    const previous = JSON.parse(readFileSync(join(pages, "build.json"), "utf8"));
    const kept = Object.keys(previous.files).filter((n) => n.startsWith("assets/") && !names.includes(n));
    for (const name of list(pages))
      if (!KEEP.has(name.split("/")[0]) && !kept.includes(name)) rmSync(join(pages, name));
    cpSync(site, pages, { recursive: true, force: true });
    const wrong = names.filter((n) => sha(readFileSync(join(site, n))) !== sha(readFileSync(join(pages, n))));
    if (wrong.length) throw new Error(`staged files differ from the build: ${wrong.join(", ")}`);
    git(pages, "add", "-A");
    if (git(pages, "status", "--porcelain")) {
      git(pages, "commit", "-qm", `Publish Workbench ${commit} on Tecos ${build.tecos.commit.slice(0, 7)}`);
      git(pages, "push", "-q", "origin", "HEAD:gh-pages");
      console.log(`pushed gh-pages ${git(pages, "rev-parse", "--short", "HEAD")}`);
    }
  }

  let bad = await differences(names);
  for (let tries = 0; bad.length && !checkOnly && tries < 20; tries++) {
    await new Promise((done) => setTimeout(done, 6_000));
    bad = await differences(bad);
  }
  if (bad.length) throw new Error(`public files differ from ${commit}: ${bad.slice(0, 8).join(", ")} (${bad.length} in all)`);
  // Once more over the whole site, now that the last file has arrived.
  if (!checkOnly && (bad = await differences(names)).length) throw new Error(`public files changed: ${bad.join(", ")}`);
  console.log(`${SITE} serves ${commit}: ${names.length} files match`);

  // The same files, now public: a failure here is reported after publication.
  if (!checkOnly) {
    execFileSync(process.execPath, ["--test", "test/starter-launch-browser.test.mjs"], {
      cwd: root, stdio: "inherit", env: { ...process.env, RELEASE_SITE: site },
    });
  }
} catch (error) {
  console.error(`publish: ${error.message}`);
  process.exitCode = 1;
} finally {
  if (existsSync(pages)) git(root, "worktree", "remove", "--force", pages);
  rmSync(work, { recursive: true, force: true });
}
