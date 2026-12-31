// Route touch-keyboard edits to
// the VDP screen in Chromium at a
// phone-sized viewport, on a first
// visit's Emulator page. Tap the canvas,
// then enter dir c:*.c* through
// beforeinput and input on the focused
// text field. Do not inject canvas
// keydown events. Check the resulting
// directory output, which the pattern
// keeps to one screen without a pause.
// Run npm run tecos before this test.

import { test } from "node:test";
import assert from "node:assert/strict";
import { fromTecos } from "./lib/root.mjs";
import { disk } from "./lib/commander.mjs";
import { card } from "./lib/assets.mjs";
import { web } from "./lib/page.mjs";
import { serve } from "./lib/serve.mjs";
import { startOnVdp } from "./lib/workbench.mjs";

/**
 * Simulate text-field keyboard edits.
 * Dispatch beforeinput per character.
 * Unless cancelled, update the value
 * and dispatch input. "\n" means Enter.
 */
function phoneType(text) {
  const el = document.activeElement;
  for (const ch of text) {
    const inputType = ch === "\n" ? "insertLineBreak" : "insertText";
    const data = ch === "\n" ? null : ch;
    const before = new InputEvent("beforeinput", { inputType, data, bubbles: true, cancelable: true });
    if (!el.dispatchEvent(before)) continue;
    const at = el.selectionEnd ?? el.value.length;
    el.value = el.value.slice(0, el.selectionStart ?? at) + ch + el.value.slice(at);
    el.selectionStart = el.selectionEnd = at + 1;
    el.dispatchEvent(new InputEvent("input", { inputType, data, bubbles: true }));
  }
}

test("on a phone, tapping the screen and typing dir c:*.c* on the phone's keyboard lists the directory", async (t) => {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => {
    server.close();
  });
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const context = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await startOnVdp(page); // The VDP's text is read here.
  await page.goto(`http://127.0.0.1:${server.address().port}/#/emulator`);
  await page.waitForFunction(() => document.querySelector("[data-testid=serial]")?.textContent.includes("[power on]"), null, { timeout: 30_000 });

  await page.tap("[data-testid=vdp]");
  const focused = await page.evaluate(() => {
    const el = document.activeElement;
    return { tag: el?.tagName, id: el?.getAttribute("aria-label"), autocorrect: el?.getAttribute("autocorrect"), autocapitalize: el?.getAttribute("autocapitalize"), spellcheck: el?.spellcheck };
  });
  assert.ok(
    focused.tag === "TEXTAREA" || focused.tag === "INPUT",
    `tapping the screen focused ${focused.tag}#${focused.id}, not a text field, so no phone keyboard comes up`,
  );
  assert.deepEqual([focused.autocorrect, focused.autocapitalize, focused.spellcheck], ["off", "off", false], "autocorrect, autocapitalise and spellcheck are off");
  assert.ok(await page.isVisible("[data-testid=touchkeys]"), "the row of keys a phone keyboard lacks is shown");

  // Read the running machine's screen
  // through the page's test hook.
  const screen = () => page.evaluate(() => globalThis.tecos.screen());
  await page.waitForFunction(() => globalThis.tecos?.screen().some((l) => /^A:WORK>$/.test(l)), null, { timeout: 60_000 });

  assert.equal(await page.evaluate(() => document.activeElement?.getAttribute("aria-label")), focused.id,
    "startup completion preserves the phone keyboard's focus");
  await page.evaluate(phoneType, "dir c:*.c*");
  await page.waitForFunction(() => globalThis.tecos.screen().includes("A:WORK>dir c:*.c*_"));
  await page.evaluate(phoneType, "\n");
  await page.waitForFunction(() => globalThis.tecos.screen().some((l) => /^ \d+ free on C:SYSTEM$/.test(l)), null, { timeout: 60_000 });
  const lines = await screen();
  // A fresh card's directory is in name order. DIR keeps that order in two
  // groups: files of one 16 KiB extent, then the larger ones.
  const system = disk(await card(), "SYSTEM");
  const all = system.list().sort((a, b) => a.entries[0].index - b.entries[0].index);
  assert.deepEqual(all.map((f) => f.key), all.map((f) => f.key).sort(), "SYSTEM's directory is in name order");
  const found = all.filter((f) => !f.system && f.name.split(".")[1]?.startsWith("C"));
  const large = (f) => f.bytes > 16384;
  const rows = [...found.filter((f) => !large(f)), ...found.filter(large)].map((f, i) =>
    (i === 0 ? ">" : " ") + f.name.padEnd(12) + String(f.bytes).padStart(7));
  assert.ok(rows.length > 1);
  assert.deepEqual(lines.slice(0, rows.length + 3),
    [" Volume: C:SYSTEM", ...rows, ` ${found.length} files, ${found.reduce((n, f) => n + f.bytes, 0)} bytes`,
      ` ${system.freeBytes()} free on C:SYSTEM`], `the whole directory in the viewer:\n${lines.join("\n")}`);
  await page.keyboard.press("Escape");
  await page.waitForFunction(() => globalThis.tecos.screen().includes("A:WORK>"));
  assert.deepEqual(errors, []);
});
