// The starter card's recipe and files, served beside the page under starter/,
// where the application builds the card from them with Tecos's own library.
// They come from Tecos's build in the tec-os submodule (npm run tecos at the
// top of the repository), checked first against pins.json by the same check
// the emulator's build uses, so the application and the emulator get the
// same card.

import { execFileSync } from "node:child_process";
import { readFileSync, readdirSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const dist = resolve(root, "tec-os/dist");

/** The files under starter/, by the path the page asks for. */
function starterFiles() {
  const files = new Map([["recipe.json", resolve(dist, "starter.recipe.json")]]);
  for (const name of readdirSync(resolve(dist, "files"))) files.set(`files/${name}`, resolve(dist, "files", name));
  return files;
}

export function starterCard() {
  let files;
  return {
    name: "starter-card",
    buildStart() {
      try {
        execFileSync(process.execPath, [resolve(root, "tools/tecos.mjs"), "--check"], { stdio: ["ignore", "ignore", "pipe"] });
      } catch (e) {
        this.error(`the starter card's files don't match pins.json; run npm run tecos at the top of the repository.\n${e.stderr ?? e.message}`);
      }
      files = starterFiles();
    },
    configureServer(server) {
      server.middlewares.use("/starter/", (req, res, next) => {
        const path = files?.get(decodeURIComponent(req.url.split("?")[0].slice(1)));
        if (!path) return next();
        res.setHeader("Content-Type", path.endsWith(".json") ? "application/json" : "application/octet-stream");
        res.end(readFileSync(path));
      });
    },
    generateBundle() {
      for (const [name, path] of files) this.emitFile({ type: "asset", fileName: `starter/${name}`, source: readFileSync(path) });
    },
  };
}
