// Browser-only asset preparation avoids
// loading the Node emulator in tests
// that execute the guest in Chromium.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { buildRecipe } from "../../tec-os/tools/lib/recipe.mjs";
import { ROOT } from "./root.mjs";

export const APP = resolve(ROOT, "app");
export const DIST = resolve(APP, "dist");

/** Build the Workbench into app/dist, as npm run build there does, but without its type check. */
export function build() {
  execFileSync(process.execPath, [resolve(APP, "node_modules/vite/bin/vite.js"), "build", "--logLevel", "error"], { cwd: APP, stdio: ["ignore", "pipe", "pipe"] });
}

// test/run.mjs has built app/dist already when APP_BUILT is set.
let built = process.env.APP_BUILT === "1";
/** Build app/dist once per test process. */
export function web() {
  if (!built) build();
  built = true;
}

/** Load the page card recipe. */
export function recipe() {
  web();
  return JSON.parse(readFileSync(resolve(DIST, "starter/recipe.json"), "utf8"));
}

/**
 * Build a card from the recipe using
 * the page's distribution-file paths,
 * which are under starter/.
 */
export async function card(r = recipe()) {
  return buildRecipe(r, async (url) => new Uint8Array(readFileSync(resolve(DIST, "starter", url))));
}

/**
 * The page's recipe with volume LABEL
 * on A: in place of SYSTEM, as CD A:LABEL
 * leaves the card.
 */
export function recipeOn(label, r = recipe()) {
  const out = structuredClone(r);
  if (!out.volumes.some((v) => v.label === label)) throw new Error(`the card has no volume ${label}`);
  for (const v of out.volumes) {
    if (v.label === label) v.mount = "A";
    else if (v.mount === "A") delete v.mount;
  }
  return out;
}
