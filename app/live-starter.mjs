import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

const preview = process.env.VITE_WORKBENCH_PREVIEW === "1";
export const live = preview ? "b45cdfe0d12de3d83a55532528138bf7d35f8260" : "f2874062c51fdbd361bdf2fc345b95fcad94fed8";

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
    preview ? "80692db68130b98652612475144eee192a56dc6d542b51383ca6ccacdd218cab" :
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
    const sha256 = "d9343acb15d7b90e63702386b25e5c301e3f0a210f741b4dc2948a118e575097";
    const data = checked(resolve(path, "TAS.COM"), sha256);
    assets.set("files/TAS.COM", data);
    for (const component of recipe.components) {
      const file = component.files[0];
      if (component.name === "TAS.COM") Object.assign(file, { bytes: data.length, sha256 });
      if (component.name.startsWith("EXAMPLE.") && file.drive === "SYSTEM") {
        const name = component.name.replace("EXAMPLE.", "HELLO.");
        component.id = "system-" + name.toLowerCase().replace(".", "-");
        component.name = file.name = name;
        assets.set("files/" + name, assets.get(file.url));
        file.url = "files/" + name;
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
  recipe.instruction = "LIVE HELLO opens the example on SYSTEM. LIVE GREET starts a project. E edits. Esc cancels a draft. Esc from the listing returns to Debug. In Debug, S saves the COM and TBG. L reloads from disk. Q quits. Use CD C:ASM then C:LIVEX HELLO to export HELLO.ASM on SYSTEM. CD A:BASIC, CD A:MON3 and CD A:GAMES select other volumes. CD A:SYSTEM returns home. SHELL.SVC loads file commands on demand. B: is your work disk.";
  const common = new Set(["LIVE.SVC", "LIVEDSK.SVC", "LIVEED.SVC", "LIVEDBG.SVC", "LIVEDBG.HLP",
    "SHELL.SVC", "STARTUP.CMD", "VDP.SVC", "GLCD.SVC"]);
  const volumes = {
    SYSTEM: ["HELLO.COM", "HELLO.TBG"],
    ASM: ["TED.COM", "TAS.COM", "LIVEX.COM", "SAMPLE.ASM", "DEMO.ASM", "LIFE.ASM",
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
    [{ bytes: 829, sha256: "ccff6ae099345266bb65ce45b78d9673bf37615cb731cdb44513bfce0e6eac00" },
    { bytes: 836, sha256: "704850b35329b75351b15ff2a54e400d051d1f4abbeeefb25c63caaeefa77417" },
    { bytes: 825,
      sha256: "0a1ee9dd988499e9f6bdaa42199e34d9ebbbf643d82cd5b3fd4d381c7b92a18b",
    }].some(version => isFile(a.read("LIVE.SVC"), version));
  const requested = old.split(/\r?\n/).some(line =>
    pieces(line).some(({ text }) => /^:?SHELL\.SVC$/i.test(text.trim())));
  const first = shell && (!independent || requested) ? ["SHELL.SVC", ...display1] : display1;`);
}
