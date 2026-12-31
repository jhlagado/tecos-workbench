// What the application takes from Tecos's build in the tec-os submodule
// (npm run tecos at the top of the repository): the starter card's recipe and
// files under starter/, where the Cards page builds the card from them, and
// the ROM and its symbols under roms/, which the emulator runs. All are
// checked first against pins.json by the same check the Viewer's build makes,
// so the two get the same machine and the same card.
//
// The ROM's font comes with notices, which ship as the Viewer ships them:
// checked by its hash, as FONT-NOTICES.txt beside the page and inline in it.
//
// The machine's runtime, @jhlagado/debug80-runtime, is the one Tecos installs:
// every import of it resolves through the submodule, so there is one copy at
// Tecos's pinned version.
//
// A build names what it was built from, as the Viewer's does: the page says
// which commits of this repository and Tecos it holds, and build.json, written
// last, records both full commits, whether each tree was clean, and the hash
// of every file beside it. A build from a changed tree says so.

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

import { intelHex } from "../tec-os/tools/diag.mjs";
import { checkGuestProfile } from "../tools/guest-profile.mjs";
import { validateNotice } from "../tools/notices.mjs";
import { cardFiles } from "../tools/tecos.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const tecos = resolve(root, "tec-os");
const dist = resolve(tecos, "dist");
const RUNTIME = /^@jhlagado\/debug80-runtime(\/|$)/;

/** The ROM's symbols as the emulator reads them: each label with a numeric address. */
function symbols() {
  const d8 = JSON.parse(readFileSync(resolve(dist, "tecos.d8.json"), "utf8"));
  const labels = d8.symbols
    .filter((s) => typeof (s.address ?? s.value) === "number")
    .map((s) => ({ name: s.name, address: s.address ?? s.value }));
  return Buffer.from(JSON.stringify(labels));
}

/** The font notices, checked: the text beside the page and the HTML in it. */
const notices = () => validateNotice(new Uint8Array(readFileSync(resolve(dist, "FONT-NOTICES.txt"))), "directory");

/** Each file served beside the page, by its path there, as a function giving its bytes. */
function assets() {
  const files = new Map([
    ["starter/recipe.json", () => readFileSync(resolve(dist, "starter.recipe.json"))],
    ["roms/tecos.bin", () => readFileSync(resolve(dist, "tecos.rom"))],
    ["roms/tecos.rom", () => readFileSync(resolve(dist, "tecos.rom"))],
    ["roms/tecos.hex", () => Buffer.from(intelHex(readFileSync(resolve(dist, "tecos.rom")), 0))],
    ["roms/tecos.symbols.json", symbols],
    ["FONT-NOTICES.txt", () => notices().external],
  ]);
  for (const name of cardFiles(resolve(dist, "files"))) files.set(`starter/files/${name}`, () => readFileSync(resolve(dist, "files", name)));
  return files;
}

const git = (dir, ...args) => execFileSync("git", ["-C", dir, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim();

/** Each repository's full commit and whether its tracked tree is clean. */
export function sourceState() {
  return {
    workbench: { commit: git(root, "rev-parse", "HEAD"), clean: git(root, "status", "--porcelain") === "" },
    tecos: { commit: git(tecos, "rev-parse", "HEAD"), clean: git(tecos, "status", "--porcelain") === "" },
  };
}

/** Every file under DIR but build.json, by path, with its SHA-256. */
export function outputHashes(dir) {
  const files = {};
  const walk = (rel) => {
    for (const e of readdirSync(resolve(dir, rel), { withFileTypes: true })) {
      const path = rel ? `${rel}/${e.name}` : e.name;
      if (e.isDirectory()) walk(path);
      else if (path !== "build.json") files[path] = createHash("sha256").update(readFileSync(resolve(dir, path))).digest("hex");
    }
  };
  walk("");
  return Object.fromEntries(Object.entries(files).sort(([a], [b]) => (a < b ? -1 : 1)));
}

/** The page's words for what it was built from. */
export function buildLabel(state) {
  const short = (side) => side.commit.slice(0, 7) + (side.clean ? "" : " with changes");
  return `Built from tecos-workbench ${short(state.workbench)} and tec-os ${short(state.tecos)}.`;
}

export function tecosAssets() {
  let files;
  let before;
  let outDir;
  let building = false;
  let failed = false;
  return {
    name: "tecos-assets",
    configResolved(config) {
      outDir = resolve(config.root, config.build.outDir);
      building = config.command === "build";
    },
    buildStart() {
      // An old record goes first, so a build that fails certifies nothing.
      if (building) rmSync(resolve(outDir, "build.json"), { force: true });
      before = sourceState();
      try {
        execFileSync(process.execPath, [resolve(root, "tools/tecos.mjs"), "--check"], { stdio: ["ignore", "ignore", "pipe"] });
      } catch (e) {
        this.error(`Tecos's build doesn't match pins.json; run npm run tecos at the top of the repository.\n${e.stderr ?? e.message}`);
      }
      try {
        checkGuestProfile();
      } catch (e) {
        this.error(`The guest cache's profile doesn't match Tecos's ROM: ${e.message}`);
      }
      files = assets();
      notices();
    },
    transformIndexHtml(html) {
      if (html.split("</body>").length !== 2) throw new Error("index.html needs exactly one </body> for the font notices");
      const state = before ?? sourceState();
      const identity = `<meta name="workbench-build" content="${state.workbench.commit}/${state.tecos.commit}">`;
      html = html.replace("</head>", `  ${identity}\n  </head>`);
      const label = `<p class="build" data-testid="build">${buildLabel(state)}</p>`;
      return html.replace("</body>", () => `  <footer class="notices">${label}${notices().html}</footer>\n  </body>`);
    },
    async resolveId(source, importer, options) {
      if (!RUNTIME.test(source) || options?.custom?.["tecos-assets"]) return null;
      return this.resolve(source, resolve(tecos, "package.json"), { ...options, skipSelf: true, custom: { "tecos-assets": true } });
    },
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const bytes = files?.get(decodeURIComponent(req.url.split("?")[0].slice(1)));
        if (!bytes) return next();
        res.setHeader("Content-Type", req.url.includes(".json") ? "application/json" : "application/octet-stream");
        res.end(bytes());
      });
    },
    generateBundle() {
      for (const [fileName, bytes] of files) this.emitFile({ type: "asset", fileName, source: bytes() });
    },
    // The record goes last, so a failed build leaves none, and a tree that
    // changed while it built is recorded as changed.
    buildEnd(error) {
      if (error) failed = true;
    },
    renderError() {
      failed = true;
    },
    closeBundle() {
      if (!building || failed) return;
      const after = sourceState();
      const clean = (side) => before[side].commit === after[side].commit && before[side].clean && after[side].clean;
      const record = {
        format: "tecos-workbench-build-v1",
        workbench: { commit: after.workbench.commit, clean: clean("workbench") },
        tecos: { commit: after.tecos.commit, clean: clean("tecos") },
        files: outputHashes(outDir),
      };
      writeFileSync(resolve(outDir, "build.json"), JSON.stringify(record, null, 2) + "\n");
    },
  };
}
