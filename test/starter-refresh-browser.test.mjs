// A saved card powered on in Chromium gets the starter card's current
// programs and services: CMDR.COM is installed or updated and a missing
// LIVEX.COM comes back. TC.COM and TECO.COM, its earlier names, are retired. The user's own files, an edited
// source and LIVE's HELLO project stay as they were. The page builds
// the starter card from its own starter/ and saves the refreshed card. When
// the starter card can't be had, the card boots with its own programs and the
// serial terminal says why. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { prompt, serial, storedImage } from "./lib/workbench.mjs";

const volume = (image, label) => {
  const v = findVolume(parseContainer(image), label);
  return new CpmVolume(volumePayload(image, v), v.g);
};
const text = (s) => Buffer.from(s.replace(/\n/g, "\r\n") + "\x1a", "latin1");
const PROGRAMS = ["SYSTEM", "ASM", "BASIC"];

/** SYSTEM still has TC.COM and ASM TECO.COM, BASIC an older CMDR.COM and no LIVEX.COM. */
async function savedCard() {
  const starter = await card();
  const image = starter.slice();
  const cmdr = volume(starter, "SYSTEM").read("CMDR.COM");
  const older = cmdr.slice(0, cmdr.length - 1024);
  for (const label of ["SYSTEM", "ASM"]) volume(image, label).erase("CMDR.COM");
  volume(image, "ASM").write("TECO.COM", older);
  volume(image, "BASIC").write("CMDR.COM", older);
  volume(image, "BASIC").erase("LIVEX.COM");
  const system = volume(image, "SYSTEM");
  system.write("TC.COM", older);
  system.write("SAMPLE.ASM", Buffer.concat([Buffer.from("; my change\r\n", "latin1"), Buffer.from(system.read("SAMPLE.ASM"))]));
  const sample = system.read("SAMPLE.ASM");
  system.write("HELLO.COM", Uint8Array.of(0xc9));
  system.write("MINE.COM", Uint8Array.of(0xc9));
  volume(image, "WORK").write("NOTES.TXT", text("mine\n"));
  return { starter, image, cmdr, older, sample };
}

async function browse(t) {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  return { browser, url: `http://127.0.0.1:${server.address().port}/` };
}

const saved = (page) => page.waitForFunction(() => document.querySelector("[data-testid=saving]")?.textContent === "Saved", null, { timeout: 60_000 });

test("power-on brings a saved card's programs up to the starter card's and keeps the user's files and edited sources", { timeout: 180_000 }, async (t) => {
  const { browser, url } = await browse(t);
  const { starter, image, cmdr, sample } = await savedCard();
  const { context, page, errors, id } = await open(browser, url, image, "vdp", "40");
  await prompt(page);
  await saved(page);
  const stored = await storedImage(page, id);
  for (const label of PROGRAMS) assert.deepEqual(volume(stored, label).read("CMDR.COM"), cmdr, `${label}:CMDR.COM is the starter card's`);
  assert.equal(volume(stored, "ASM").find("TECO.COM"), undefined, "ASM's TECO.COM was retired");
  assert.deepEqual(volume(stored, "BASIC").read("LIVEX.COM"), volume(starter, "BASIC").read("LIVEX.COM"), "BASIC:LIVEX.COM is back");
  const system = volume(stored, "SYSTEM");
  assert.equal(system.find("TC.COM"), undefined, "SYSTEM's TC.COM was retired");
  assert.deepEqual(system.read("SAMPLE.ASM"), sample, "the edited source stays");
  assert.deepEqual(system.read("HELLO.COM").slice(0, 1), Uint8Array.of(0xc9), "LIVE's HELLO project stays");
  assert.ok(system.find("MINE.COM"), "the user's program stays");
  assert.ok(volume(stored, "WORK").find("NOTES.TXT"), "the user's file stays");
  assert.doesNotMatch(await serial(page), /starter card|update /, "nothing to report");
  assert.deepEqual(errors, []);
  await context.close();
});

test("a card whose starter card can't be fetched boots with its own programs, and the serial terminal says why", { timeout: 180_000 }, async (t) => {
  const { browser, url } = await browse(t);
  const { image, older } = await savedCard();
  const setup = (context) => context.route(/\/starter\/recipe\.json$/, (r) => r.fulfill({ status: 503 }));
  const { context, page, errors, id } = await open(browser, url, image, "vdp", "40", { setup });
  await prompt(page);
  await page.waitForFunction(() => /couldn't build the current starter card/.test(document.querySelector("[data-testid=serial]")?.textContent ?? ""));
  assert.match(await serial(page), /starter\/recipe\.json: 503/, "the reason");
  await saved(page);
  const stored = await storedImage(page, id);
  const system = volume(stored, "SYSTEM");
  assert.deepEqual(system.read("TC.COM"), older, "SYSTEM's TC.COM stays");
  assert.equal(system.find("CMDR.COM"), undefined, "there was no update on SYSTEM");
  assert.deepEqual(volume(stored, "ASM").read("TECO.COM"), older, "ASM's TECO.COM stays");
  assert.deepEqual(volume(stored, "BASIC").read("CMDR.COM"), older, "BASIC's CMDR.COM is the card's own");
  assert.equal(volume(stored, "BASIC").find("LIVEX.COM"), undefined);
  assert.deepEqual(errors, []);
  await context.close();
});
