// The Workbench's build starts clean, and Tecos's precheck verifies the
// starter recipe. Run npm run tecos before this test.

import { mkdirSync, readFileSync, rmSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { test } from "node:test";
import assert from "node:assert/strict";
import { ROOT } from "./lib/root.mjs";
import { DIST, build } from "./lib/assets.mjs";
import { cardFiles, problems } from "../tools/tecos.mjs";

test("the build starts clean: a file left in app/dist from an older build doesn't reach the page", { timeout: 300_000 }, () => {
  mkdirSync(resolve(DIST, "starter/files"), { recursive: true });
  writeFileSync(resolve(DIST, "starter/files/EDIT.COM"), Uint8Array.from([0xc9]));
  build();
  assert.deepEqual(cardFiles(resolve(DIST, "starter/files")), cardFiles(resolve(ROOT, "tec-os/dist/files")));
});

test("the firmware precheck verifies the starter recipe", { concurrency: false }, async (t) => {
  const path = resolve(ROOT, "tec-os/dist/starter.recipe.json");
  const original = readFileSync(path);
  const valid = JSON.parse(original);
  const sample = (recipe) => recipe.components.flatMap((component) => component.files)
    .find((file) => file.name === "SAMPLE.ASM");
  const source = (recipe, drive = "TED") => recipe.components.flatMap((component) => component.files)
    .find((file) => file.name === "ABI.INC" && file.drive === drive);
  // SAMPLE.ASM as pinned and as built, so the cases don't name one pin's bytes.
  const sampleBytes = readFileSync(resolve(ROOT, "tec-os/dist/files/SAMPLE.ASM")).length;
  sample(valid).bytes = sampleBytes;
  sample(valid).sha256 = JSON.parse(readFileSync(resolve(ROOT, "pins.json"), "utf8")).files["SAMPLE.ASM"];
  const cases = [
    ["stale length", (recipe) => { sample(recipe).bytes = sampleBytes + 1; }, new RegExp(`SAMPLE\\.ASM has ${sampleBytes} bytes, recipe says ${sampleBytes + 1}`)],
    ["wrong hash", (recipe) => { sample(recipe).sha256 = "0".repeat(64); }, /SAMPLE\.ASM recipe SHA-256/],
    ["duplicate name", (recipe) => { recipe.components[0].files.push({ ...sample(recipe) }); }, /declared more than once/],
    ["missing name", (recipe) => { for (const c of recipe.components) c.files = c.files.filter((f) => f.name !== "SAMPLE.ASM"); }, /SAMPLE\.ASM is missing from the recipe/],
    ["extra name", (recipe) => { recipe.components[0].files.push({ ...sample(recipe), name: "EXTRA.COM" }); }, /EXTRA\.COM is not named in pins/],
    ["wrong URL", (recipe) => { sample(recipe).url = "../SAMPLE.ASM"; }, /SAMPLE\.ASM URL must be files\/SAMPLE\.ASM/],
    ["a source volume's file under its bare name", (recipe) => { source(recipe).url = "files/ABI.INC"; }, /TED\/ABI\.INC URL must be files\/TED\/ABI\.INC/],
    ["another volume's file of the same name", (recipe) => { Object.assign(source(recipe), source(recipe, "CMDR"), { drive: "TED" }); }, /TED\/ABI\.INC URL must be files\/TED\/ABI\.INC[\s\S]*TED\/ABI\.INC recipe SHA-256/],
    ["a / in a file's name", (recipe) => { Object.assign(source(recipe), { drive: "A", name: "TED/ABI.INC" }); }, /TED\/ABI\.INC has a \/ in its name/],
    ["a bare name's pin on a source volume", (recipe) => { recipe.components[0].files.push({ ...sample(recipe), drive: "TED" }); }, /TED\/SAMPLE\.ASM is not named in pins/],
    ["wrong drive", (recipe) => { sample(recipe).drive = "B"; }, /SAMPLE\.ASM must be placed on drive A or a volume of the card, in user 0/],
    ["wrong user", (recipe) => { sample(recipe).user = 1; }, /SAMPLE\.ASM must be placed on drive A or a volume of the card, in user 0/],
    ["wrong schema", (recipe) => { recipe.schema = "unknown"; }, /unsupported schema/],
    ["wrong profile", (recipe) => { recipe.profile = "other"; }, /profile must be tecos/],
    ["missing components", (recipe) => { delete recipe.components; }, /components must be an array/],
    ["invalid file list", (recipe) => { recipe.components[0].files = null; }, /component files must be an array/],
    ["invalid file", (recipe) => { recipe.components[0].files[0] = null; }, /file declarations must have a name/],
    ["missing A volume", (recipe) => { recipe.volumes = []; }, /one writable G2M volume mounted at A/],
    ["duplicate A volume", (recipe) => { recipe.volumes.push({ ...recipe.volumes[0] }); }, /one writable G2M volume mounted at A/],
    ["read-only A volume", (recipe) => { recipe.volumes[0].readOnly = true; }, /one writable G2M volume mounted at A/],
    ["numeric read-only A volume", (recipe) => { recipe.volumes[0].readOnly = 1; }, /one writable G2M volume mounted at A/],
    ["string read-only A volume", (recipe) => { recipe.volumes[0].readOnly = "true"; }, /one writable G2M volume mounted at A/],
    ["duplicate lowercase A mount", (recipe) => { recipe.volumes[1].mount = "a"; }, /one writable G2M volume mounted at A/],
    ["duplicate colon A mount", (recipe) => { recipe.volumes[1].mount = "A:"; }, /one writable G2M volume mounted at A/],
    ["wrong A geometry", (recipe) => { recipe.volumes[0].geometry = "G8M"; }, /one writable G2M volume mounted at A/],
    // Fields the structural checks don't read are pinned through the canonical digest.
    ["changed B geometry", (recipe) => { recipe.volumes[1].geometry = "G1M"; }, /canonical SHA-256 is [0-9a-f]{64}, not the pinned/],
    ["a volume naming writeBehind", (recipe) => { recipe.volumes[1].writeBehind = false; }, /volume WORK names writeBehind, which Tecos refuses/],
    ["extra volume", (recipe) => { recipe.volumes.push({ geometry: "G1M", label: "EXTRA" }); }, /canonical SHA-256 is [0-9a-f]{64}, not the pinned/],
    ["empty component", (recipe) => { recipe.components.push({ id: "empty", name: "EMPTY", files: [] }); }, /canonical SHA-256 is [0-9a-f]{64}, not the pinned/],
    ["extra file field", (recipe) => { sample(recipe).readOnly = true; }, /canonical SHA-256 is [0-9a-f]{64}, not the pinned/],
    ["changed instruction", (recipe) => { recipe.instruction = "changed"; }, /canonical SHA-256 is [0-9a-f]{64}, not the pinned/],
  ];
  try {
    await t.test("matching recipe", () => {
      writeFileSync(path, JSON.stringify(valid));
      assert.deepEqual(problems(), []);
    });
    for (const mount of ["a", "A:"]) {
      await t.test(`matching A volume spelled ${mount}`, () => {
        const recipe = structuredClone(valid);
        recipe.volumes[0].mount = mount;
        writeFileSync(path, JSON.stringify(recipe));
        assert.deepEqual(problems(), []);
      });
    }
    for (const [name, change, diagnostic] of cases) {
      await t.test(name, () => {
        const recipe = structuredClone(valid);
        change(recipe);
        writeFileSync(path, JSON.stringify(recipe));
        assert.match(problems().join("\n"), diagnostic);
      });
    }
    await t.test("a link or an empty folder among the card's files", () => {
      writeFileSync(path, JSON.stringify(valid));
      const files = resolve(ROOT, "tec-os/dist/files");
      const link = resolve(files, "LINK.ASM");
      const empty = resolve(files, "EMPTY");
      try {
        symlinkSync("SAMPLE.ASM", link);
        mkdirSync(empty);
        const found = problems().join("\n");
        assert.match(found, /files\/LINK\.ASM is neither a file nor a folder/);
        assert.match(found, /files\/EMPTY is a folder without files/);
        assert.throws(() => cardFiles(files), /LINK\.ASM is neither a file nor a folder/);
      } finally {
        rmSync(link, { force: true });
        rmSync(empty, { recursive: true, force: true });
      }
    });
    await t.test("missing recipe", () => {
      unlinkSync(path);
      assert.match(problems().join("\n"), /starter\.recipe\.json is missing/);
    });
    await t.test("malformed recipe", () => {
      writeFileSync(path, "{");
      assert.match(problems().join("\n"), /cannot be read as JSON/);
    });
    await t.test("non-object recipe", () => {
      writeFileSync(path, "null");
      assert.match(problems().join("\n"), /must be an object/);
    });
  } finally {
    writeFileSync(path, original);
  }
});
