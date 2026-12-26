// A text file from the PC, with LF line ends, uploaded to A: of the running
// card with the Card page's default Copy as setting goes on as CP/M text, and
// TED opens it cleanly. Download in the same setting gives a text file back
// with LF line ends and no ^Z, and a service file byte for byte. Run npm run
// tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { card, web } from "./lib/page.mjs";
import { ROOT, fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { cardPage, chooseVolume, downloadFile, emulatorPage, fileRow, prompt, screen, storedImage, toast, type, upload } from "./lib/workbench.mjs";

const SOURCE = "; SNAKE0.Z80\n        ORG  0100H\nSTART:  LD   C,9\n        LD   DE,MSG\n        CALL 5\n        RET\nMSG:    DB   \"SNAKE$\"\n";

async function start(t, route) {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const original = await card();
  return { original, ...(await open(browser, `http://127.0.0.1:${server.address().port}/`, original, "vdp", "40", { route })) };
}

test("an LF .z80 file uploaded to the running card with the default setting opens in TED with no EDIT error", { timeout: 180_000 }, async (t) => {
  const { original, context, page, errors, id } = await start(t);
  await prompt(page);
  await cardPage(page, id);
  await page.getByTestId("in-emulator").waitFor();
  assert.equal(await page.getByLabel("Copy as").inputValue(), "auto", "the default is text or binary, by file");
  // Files go on the running card only while Tecos waits at its prompt, which it does now.
  const uploadButton = page.getByRole("button", { name: "Upload…", exact: true });
  for (let i = 0; i < 600 && !(await uploadButton.isEnabled()); i += 1) await page.waitForTimeout(100);
  assert.ok(await uploadButton.isEnabled(), "Upload is offered at the prompt");
  await upload(page, [{ name: "snake0.z80", text: SOURCE }]);
  await toast(page, "SNAKE0.Z80 added to WORK");
  await fileRow(page, "SNAKE0.Z80").waitFor({ timeout: 60_000 });
  const dir = process.env.TEST_EVIDENCE_DIR;
  if (dir) {
    mkdirSync(dir, { recursive: true });
    await page.screenshot({ path: join(dir, "copy-import.png"), fullPage: true });
  }

  // The change is saved before the machine resets, so the library has it now.
  const image = await storedImage(page, id);
  assert.equal(image.length, original.length, "the complete stored card");
  const v = findVolume(parseContainer(image), "A");
  const stored = Buffer.from(new CpmVolume(volumePayload(image, v), v.g).read("SNAKE0.Z80"));
  const crlf = Buffer.from(SOURCE.replace(/\n/g, "\r\n") + "\x1a");
  assert.deepEqual(stored.subarray(0, crlf.length), crlf, "CRLF line ends and ^Z on the card");
  assert.ok(stored.subarray(crlf.length).every((b) => b === 0x1a), "the record padded with ^Z, not 00h");

  // The machine reset after the upload, as a reset clears Tecos's block cache.
  await emulatorPage(page);
  await prompt(page);
  await type(page, "ted snake0.z80\n");
  await page.waitForFunction(
    () => globalThis.tecos.screen().some((l) => /^TED +SNAKE0\.Z80 +L1 C1/.test(l)) || globalThis.tecos.screen().some((l) => /EDIT error/.test(l)),
    null,
    { timeout: 60_000 },
  );
  const lines = await screen(page);
  assert.ok(!lines.some((l) => /EDIT error/.test(l)), `no EDIT error:\n${lines.join("\n")}`);
  assert.equal(lines[0], "; SNAKE0.Z80", `the file's first line at the top:\n${lines.join("\n")}`);
  assert.ok(lines.includes('MSG:    DB   "SNAKE$"'), "its last line");
  assert.deepEqual(errors, []);
  await context.close();
});

test("Download in the default setting gives SAMPLE.ASM back as LF text and MON3.SVC byte for byte", { timeout: 180_000 }, async (t) => {
  const { context, page, errors, id } = await start(t, "#/cards");
  await cardPage(page, id);
  assert.equal(await page.getByLabel("Copy as").inputValue(), "auto", "the default is text or binary, by file");
  await chooseVolume(page, "ASM");
  const sample = await downloadFile(page, "SAMPLE.ASM");
  assert.deepEqual(sample, readFileSync(resolve(ROOT, "tec-os/programs/SAMPLE.ASM")), "SAMPLE.ASM as its LF source, with no CR and no ^Z");
  await chooseVolume(page, "SYSTEM");
  const binary = await downloadFile(page, "MON3.SVC");
  const pinned = readFileSync(resolve(ROOT, "tec-os/dist/files/MON3.SVC"));
  assert.deepEqual(binary.subarray(0, pinned.length), pinned, "MON3.SVC byte for byte");
  assert.ok(binary.length % 128 === 0 && binary.length - pinned.length < 128 && binary.subarray(pinned.length).every((b) => b === 0), "then only its last record's 00h padding");
  assert.deepEqual(errors, []);
  await context.close();
});
