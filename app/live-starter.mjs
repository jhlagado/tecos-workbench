import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

if (process.env.VITE_WORKBENCH_LIVE !== "1" || process.env.VITE_WORKBENCH_PREVIEW === "1") {
  throw Error("Build this branch only as the separate LIVE test edition");
}
export const live = "5d4977ac62627806c3a63a7e00d6449576d4e792";

function checked(path, expected) {
  const bytes = readFileSync(path);
  if (createHash("sha256").update(bytes).digest("hex") !== expected) throw Error("Unexpected starter input " + path);
  return bytes;
}

// Keep the machine and the starter separate. The LIVE recipe covers the
// shell, both overlays, help, sample projects and the other card files.
export function starter(files) {
  const dir = process.env.LIVE_CANDIDATE;
  if (!dir) throw Error("Set LIVE_CANDIDATE to the LIVE build/candidate directory");
  const recipe = JSON.parse(checked(resolve(dir, "starter.recipe.json"),
    "204524f91f8dbaee20eaddc1fbf8a975beefa1fb8fcb5d1a2c6b7636d44b887d"));
  recipe.id = "tecos-live";
  recipe.revision = live.slice(0, 7);
  recipe.name = "Unified LIVE test";
  const assets = new Map();
  for (const component of recipe.components) {
    if (component.name === "TAS.COM") component.description = "TAS NAME assembles NAME.ASM into NAME.COM";
    for (const file of component.files) {
      if (!assets.has(file.url)) assets.set(file.url, checked(resolve(dir, file.url), file.sha256));
    }
  }
  for (const component of recipe.components) {
    const file = component.files[0];
    if (component.name.startsWith("EXAMPLE.") && file.drive === "SYSTEM") {
      const name = component.name.replace("EXAMPLE.", "HELLO.");
      component.id = "system-" + name.toLowerCase().replace(".", "-");
      component.name = file.name = name;
      assets.set("files/" + name, assets.get(file.url));
      file.url = "files/" + name;
    }
  }
  trimStarter(recipe);
  installTrial(recipe, assets);
  const used = new Set(recipe.components.flatMap(c => c.files.map(f => f.url)));
  for (const url of assets.keys()) if (!used.has(url)) assets.delete(url);
  for (const [url, data] of assets) files.set("starter/" + url, () => data);
  files.set("starter/recipe.json", () => Buffer.from(JSON.stringify(recipe, null, 2) + "\n"));
}

const services = {
  "LIVE.SVC": ["build/rich/module/LIVE.SVC", "0bd34847c335bc19c26e33b451ccbc9e7f6eaf78beb2c987f8965d532bd25320"],
  "LIVEED.SVC": ["build/rich/module/linked.svc", "8fe101fcbda7f0386c1ddee05eb8c4fc887e0d950dd75122e60b5b097d987fae"],
  "LIVEOV1.SVC": ["build/rich/module/LIVEOV1.SVC", "042855fd927bc746854c0c64c692c797b814d780d46f7d54204ecaedc109ab15"],
  "LIVEOV2.SVC": ["build/rich/module/LIVEOV2.SVC", "ad4566249b623363292b543c6f6f53ce53b6160e5e72cddba59bdbc2b484bd61"],
  "LIVEOV3.SVC": ["build/rich/module/LIVEOV3.SVC", "89431925d62e24ef09012a90001a43202e730ae3076f0c120752434191399fbe"],
  "LIVEOV4.SVC": ["build/rich/module/LIVEOV4.SVC", "9766cb850b1fe9723dd538c8e670f4cf74bda8fde9704e5c602a5db519b6eb99"],
  "LIVEINS.SVC": ["build/rich/module/LIVEINS.SVC", "17f35a27ea9f093f753e4756be3b84f00cdb43065f343069e522ffccd6b1b42a"],
  "LIVEDSK.SVC": ["build/rich/disk/build/LIVEDSK.SVC", "e7d3bb67e108015a28a5595f6347c1bc2312169eb72d3442ba4ebac37bf3d04b"],
};
const projects = {
  "TAS.COM": ["../tbg-verified/TAS/TAS.COM", "d9343acb15d7b90e63702386b25e5c301e3f0a210f741b4dc2948a118e575097"],
  "TAS.TBG": ["../tbg-verified/TAS/SOURCE.TBG", "c03698728697f30f4c885b87b105b969982bdb0a743a054367cec0acb6f9c380"],
  "TED.COM": ["../tbg-verified/TED/TED.COM", "6a4b61549127219c3da318f46906497f32571a41d5a599fa609cf4946b38f305"],
  "TED.TBG": ["../tbg-verified/TED/SOURCE.TBG", "2d9e2ff646ddc56298f3f051bc4392888b32e098e3e3253df038a872e81ca6ce"],
};

function installTrial(recipe, assets) {
  const root = process.env.LIVE_TRIAL;
  if (!root) throw Error("Set LIVE_TRIAL to the unified LIVE checkout");
  recipe.components = recipe.components.filter(c => !["LIVE.SVC", "LIVEED.SVC", "LIVEDSK.SVC", "LIVEDBG.SVC"].includes(c.name));
  function add(inputs, drives, description) {
    for (const [name, [path, sha256]] of Object.entries(inputs)) {
      const bytes = checked(resolve(root, path), sha256);
      const url = "files/trial-" + name;
      assets.set(url, bytes);
      for (const drive of drives) {
        const id = (drive + "-" + name).toLowerCase().replace(".", "-");
        const file = { name, url, drive, bytes: bytes.length, sha256 };
        recipe.components.push({ id, name, description, files: [file] });
      }
    }
  }
  add(services, ["SYSTEM", "ASM", "BASIC", "MON3", "GAMES"], "Unified LIVE module");
  add(projects, ["SYSTEM"], "LIVE test project");
}

function trimStarter(recipe) {
  recipe.instruction = "On SYSTEM type LIVE TAS or LIVE TED. Allow about four minutes to open. Ctrl+F finds a line, F8 steps and Ctrl+S saves both files. Wait for Saved COM+TBG.";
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
export function liveHost(source) {
  const original = 'const first = shell ? ["SHELL.SVC", ...display1] : display1;';
  if (source.split(original).length !== 2) throw Error("Review the Tecos startup policy before building Workbench");
  return source.replace(original, String.raw`const independent = files.some(f => f.name === "LIVE.SVC") &&
    [{ bytes: 833, sha256: "${services["LIVE.SVC"][1]}" },
    { bytes: 829, sha256: "ccff6ae099345266bb65ce45b78d9673bf37615cb731cdb44513bfce0e6eac00" },
    { bytes: 836, sha256: "704850b35329b75351b15ff2a54e400d051d1f4abbeeefb25c63caaeefa77417" },
    { bytes: 825,
      sha256: "0a1ee9dd988499e9f6bdaa42199e34d9ebbbf643d82cd5b3fd4d381c7b92a18b",
    }].some(version => isFile(a.read("LIVE.SVC"), version));
  const requested = old.split(/\r?\n/).some(line =>
    pieces(line).some(({ text }) => /^:?SHELL\.SVC$/i.test(text.trim())));
  const first = shell && (!independent || requested) ? ["SHELL.SVC", ...display1] : display1;`);
}
