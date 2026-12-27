// A saved card keeps the programs its owner chose, including deliberate removals.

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

/** SYSTEM still has TC.COM and TECO.COM and lacks CMDR.COM and LIVEX.COM. */
async function savedCard() {
  const starter = await card();
  const image = starter.slice();
  const cmdr = volume(starter, "SYSTEM").read("CMDR.COM");
  const older = cmdr.slice(0, cmdr.length - 1024);
  const asm = volume(image, "ASM");
  const system = volume(image, "SYSTEM");
  system.erase("CMDR.COM");
  system.erase("LIVEX.COM");
  system.write("TECO.COM", older);
  system.write("TC.COM", older);
  asm.write("SAMPLE.ASM", Buffer.concat([Buffer.from("; my change\r\n", "latin1"), Buffer.from(asm.read("SAMPLE.ASM"))]));
  const sample = asm.read("SAMPLE.ASM");
  asm.write("HELLO.COM", Uint8Array.of(0xc9));
  system.write("MINE.COM", Uint8Array.of(0xc9));
  volume(image, "WORK").write("NOTES.TXT", text("mine\n"));
  return { image, older, sample };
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

test("power-on preserves personal programs, deleted tools and edited sources", { timeout: 180_000 }, async (t) => {
  const { browser, url } = await browse(t);
  const { image, older, sample } = await savedCard();
  const requests = [];
  const setup = (context) => {
    context.on("request", (r) => {
      if (new URL(r.url()).pathname.startsWith("/starter/")) requests.push(r.url());
    });
  };
  const { context, page, errors, id } = await open(browser, url, image, "vdp", "40", { setup });
  await prompt(page);
  await saved(page);
  const stored = await storedImage(page, id);
  const asm = volume(stored, "ASM");
  const system = volume(stored, "SYSTEM");
  assert.deepEqual(requests, []);
  assert.equal(system.find("CMDR.COM"), undefined);
  assert.equal(system.find("LIVEX.COM"), undefined);
  assert.deepEqual(system.read("TC.COM"), older);
  assert.deepEqual(system.read("TECO.COM"), older);
  assert.deepEqual(asm.read("SAMPLE.ASM"), sample, "the edited source stays");
  assert.deepEqual(asm.read("HELLO.COM").slice(0, 1), Uint8Array.of(0xc9), "LIVE's HELLO project stays");
  assert.ok(system.find("MINE.COM"), "the user's program stays");
  assert.ok(volume(stored, "WORK").find("NOTES.TXT"), "the user's file stays");
  assert.doesNotMatch(await serial(page), /starter card|update /, "nothing to report");
  assert.deepEqual(errors, []);
  await context.close();
});
