import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

const preview = process.env.VITE_WORKBENCH_PREVIEW === "1";
export const live = preview ? "f7b95779ed2a38d40d1ebe3f890d318a8a30d9f5" : "f2874062c51fdbd361bdf2fc345b95fcad94fed8";

function checked(path, expected) {
  const bytes = readFileSync(path);
  if (createHash("sha256").update(bytes).digest("hex") !== expected) throw Error("Unexpected starter input " + path);
  return bytes;
}

// Keep the machine and the starter separate. The LIVE recipe covers the
// shell, both overlays, help, sample projects and the other card files.
export function starter(files) {
  const dir = preview ? process.env.LIVE_CANDIDATE : process.env.LIVE_STANDARD;
  if (!dir) throw Error(preview ? "Set LIVE_CANDIDATE to the LIVE build/candidate directory" : "Set LIVE_STANDARD to the LIVE build/standard directory");
  const recipe = JSON.parse(checked(resolve(dir, "starter.recipe.json"),
    preview ? "e76143a93ed0fc1b2ee314c9fccccd5f51f12def1a0789836ddc7a4b0f3c7c58" :
    "7c8801362727997a3afa3857f17cdd2489cabb2c4d4dbe62b3c99f16d04aeb10"));
  recipe.id = "tecos-live";
  recipe.revision = live.slice(0, 7) + (preview ? "-preview" : "");
  recipe.name = preview ? "Tecos with LIVE release candidate" : "Tecos with LIVE";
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
    trimPreview(recipe);
    const used = new Set(recipe.components.flatMap(c => c.files.map(f => f.url)));
    for (const url of assets.keys()) if (!used.has(url)) assets.delete(url);
  }
  for (const [url, data] of assets) files.set("starter/" + url, () => data);
  files.set("starter/recipe.json", () => Buffer.from(JSON.stringify(recipe, null, 2) + "\n"));
}

function trimPreview(recipe) {
  recipe.instruction = "On SYSTEM type LIVE HELLO.ENV for the example. LIVE GREET.ENV starts a project. F1 shows help. F2 switches between Debug and Edit. SHELL.SVC loads the shell on demand. UNLOAD returns to the ROM prompt. CD A:ASM selects TED, TAS and TEAX. CD A:BASIC, CD A:MON3 and CD A:GAMES select other volumes. CD A:SYSTEM returns home. B: is your work disk.";
  recipe.systemFiles = ["TEA.SVC", "TBUG.SVC", "TBUG.HLP", "BAZC.RTL"];
  const common = new Set(["LIVE.SVC", "TEA.SVC", "TBUG.SVC", "TBUG.HLP", "GREET.ENV",
    "SHELL.SVC", "STARTUP.CMD", "VDP.SVC", "GLCD.SVC"]);
  const volumes = {
    SYSTEM: ["HELLO.ENV", "HELLO.TEA", "HELLO.LIN", "HELLO.REF", "HELLO.SYM"],
    ASM: ["TED.COM", "TAS.COM", "TEAX.SVC", "SAMPLE.ASM", "DEMO.ASM", "LIFE.ASM",
      "DIGTONE.INC", "RTC.INC", "FILEREC.INC"],
    BASIC: ["TED.COM", "BAZ.COM", "BAZC.COM", "BAZC.RTL", "TIMES.BAS", "BOUNCE.BAS",
      "LIFE.BAS", "CAVERNS.BAS", "CAVERNS.TXT"],
    MON3: ["TED.COM", "TAS.COM", "MON3.SVC", "MRUN.COM", "SNAKE9.ASM", "SNAKE9.BIN",
      "HELLO3.ASM", "M3DEMO.ASM"],
    GAMES: ["CAVERNS.COM", "CAVERNS.TXT", "BOUNCE.COM", "LIFE.COM", "MON3.SVC",
      "MRUN.COM", "SNAKE9.BIN"],
  };
  const life = recipe.components.find(c => c.name === "LIFE.ASM");
  life.id = "asm-life-asm";
  life.files[0].drive = "ASM";
  recipe.components = recipe.components.filter(c =>
    common.has(c.name) || volumes[c.files[0].drive].includes(c.name));
}

// The pinned host normally starts SHELL whenever it finds it on disk.
// Only the independent LIVE supervisor can honour a shell-free startup.
export function previewHost(source) {
  const original = 'const first = shell ? ["SHELL.SVC", ...display1] : display1;';
  if (source.split(original).length !== 2) throw Error("Review the Tecos startup policy before building Preview");
  return source.replace(original, String.raw`const independent = files.some(f => f.name === "LIVE.SVC") &&
    isFile(a.read("LIVE.SVC"), {
      bytes: 825,
      sha256: "0a1ee9dd988499e9f6bdaa42199e34d9ebbbf643d82cd5b3fd4d381c7b92a18b",
    });
  const requested = old.split(/\r?\n/).some(line =>
    pieces(line).some(({ text }) => /^:?SHELL\.SVC$/i.test(text.trim())));
  const first = shell && (!independent || requested) ? ["SHELL.SVC", ...display1] : display1;`);
}
