// What the application takes from Tecos's build in the tec-os submodule
// (npm run tecos at the top of the repository): the starter card's recipe and
// files under starter/, where the Cards page builds the card from them, and
// the ROM and its symbols under roms/, which the emulator runs. All are
// checked first against pins.json by the same check the Viewer's build makes,
// so the two get the same machine and the same card.
//
// The machine's runtime, @jhlagado/debug80-runtime, is the one Tecos installs:
// every import of it resolves through the submodule, so there is one copy at
// Tecos's pinned version.

import { execFileSync } from "node:child_process";
import { readFileSync, readdirSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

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

/** Each file served beside the page, by its path there, as a function giving its bytes. */
function assets() {
  const files = new Map([
    ["starter/recipe.json", () => readFileSync(resolve(dist, "starter.recipe.json"))],
    ["roms/tecos.rom", () => readFileSync(resolve(dist, "tecos.rom"))],
    ["roms/tecos.symbols.json", symbols],
  ]);
  for (const name of readdirSync(resolve(dist, "files"))) files.set(`starter/files/${name}`, () => readFileSync(resolve(dist, "files", name)));
  return files;
}

export function tecosAssets() {
  let files;
  return {
    name: "tecos-assets",
    buildStart() {
      try {
        execFileSync(process.execPath, [resolve(root, "tools/tecos.mjs"), "--check"], { stdio: ["ignore", "ignore", "pipe"] });
      } catch (e) {
        this.error(`Tecos's build doesn't match pins.json; run npm run tecos at the top of the repository.\n${e.stderr ?? e.message}`);
      }
      files = assets();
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
  };
}
