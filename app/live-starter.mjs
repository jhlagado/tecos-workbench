import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

export const live = "f2874062c51fdbd361bdf2fc345b95fcad94fed8";

function checked(path, expected) {
  const bytes = readFileSync(path);
  if (createHash("sha256").update(bytes).digest("hex") !== expected) throw Error("Unexpected starter input " + path);
  return bytes;
}

// Keep the machine and the starter separate. The LIVE recipe covers the
// shell, both overlays, help, sample projects and the other card files.
export function starter(files) {
  const dir = process.env.LIVE_STANDARD;
  if (!dir) throw Error("Set LIVE_STANDARD to the LIVE build/standard directory");
  const recipe = JSON.parse(checked(resolve(dir, "starter.recipe.json"),
    "7c8801362727997a3afa3857f17cdd2489cabb2c4d4dbe62b3c99f16d04aeb10"));
  const preview = process.env.VITE_WORKBENCH_PREVIEW === "1";
  recipe.id = "tecos-live";
  recipe.revision = live.slice(0, 7) + (preview ? "-preview" : "");
  recipe.name = "Tecos with LIVE";
  recipe.instruction = "Type LIVE HELLO.ENV to explore the example or LIVE GREET.ENV to start a project. F2 switches between Debug and Edit. TYPE LIVE.TXT lists the keys. CD A:ASM, CD A:BASIC, CD A:MON3 and CD A:GAMES select other volumes. CD A:SYSTEM returns home. B: is your work disk.";
  const assets = new Map();
  const descriptions = { "TAS.COM": "TAS NAME assembles NAME.ASM into NAME.COM", "TEA.SVC": "LIVE Editor", "TBUG.SVC": "LIVE Debugger", "TBUG.HLP": "LIVE Debugger help" };
  for (const component of recipe.components) {
    if (Object.hasOwn(descriptions, component.name)) component.description = descriptions[component.name];
    for (const file of component.files) {
      if (!assets.has(file.url)) assets.set(file.url, checked(resolve(dir, file.url), file.sha256));
    }
  }
  if (preview) {
    const path = process.env.PREVIEW_FILES;
    if (!path) throw Error("Set PREVIEW_FILES to the previous Preview starter/files directory");
    for (const [name, sha256] of [
      ["TAS.COM", "d9343acb15d7b90e63702386b25e5c301e3f0a210f741b4dc2948a118e575097"],
      ["TEAX.SVC", "5bc23ec8dd550baf055d1456e9ea0c3dde3c9bcddf55a7d1c7eb7a74057be4b9"],
    ]) {
      const data = checked(resolve(path, name), sha256);
      const url = "files/" + name;
      assets.set(url, data);
      for (const tas of recipe.components.filter(c => c.name === "TAS.COM")) {
        const drive = tas.files[0].drive;
        const file = { name, url, drive, bytes: data.length, sha256 };
        if (name === "TAS.COM") tas.files = [file];
        else recipe.components.push({ id: drive.toLowerCase() + "-teax-svc", name,
          description: "LIVE project conversion for TAS", files: [file] });
      }
    }
  }
  for (const [url, data] of assets) files.set("starter/" + url, () => data);
  files.set("starter/recipe.json", () => Buffer.from(JSON.stringify(recipe, null, 2) + "\n"));
}
