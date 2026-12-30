// Use the starter's real ROM sources and the browser's keyboard. Compare
// both modes to the file on disk, independently of Commander's variables.
import assert from "node:assert/strict";
import { test } from "node:test";
import { commanderCard, disk } from "./lib/commander.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { prompt, screen, storedImage, type } from "./lib/workbench.mjs";

test("Commander F3 and F4 on TECOS-SRC, edit, save, reload and reopen RAM.ASM", { timeout: 180_000 }, async t => {
  const image = await commanderCard();
  const source = bytes => Buffer.from(disk(bytes, "TECOS-SRC").read("RAM.ASM", { text: true })).toString("latin1");
  const original = source(image);
  const lines = original.split(/\r?\n/);
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const { page, id, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "vdp", 40);
  const key = k => page.keyboard.press(k);
  const seen = text => page.waitForFunction(s => globalThis.tecos.screen().some(row => row.includes(s)), text);
  const select = async (fromEnd = false) => {
    await prompt(page);
    await type(page, "cmdr\n");
    await seen("No files");
    await key("F7");
    await seen("TECOS-SRC");
    const picker = await screen(page);
    const target = picker.findIndex(l => l.includes("TECOS-SRC"));
    assert.ok(target > 0);
    for (let i = 1; i <= target; ++i) {
      await key("ArrowDown");
      await page.waitForFunction(n => globalThis.tecos.screen()[n].trimStart().startsWith(">"), i);
    }
    await key("Enter");
    await seen("A:TECOS-SRC");
    await page.waitForFunction(() => globalThis.tecos.screen().some(row => /^ >\S/.test(row)));
    if (fromEnd) {
      await key("Control+ArrowRight");
      await seen("RAM.ASM");
    }
    for (let i = 0; i < 52; i++) {
      if ((await screen(page)).some(row => /^ >RAM\.ASM/.test(row))) return;
      const current = (await screen(page)).find(l => l.startsWith(" >"));
      await key(fromEnd ? "ArrowUp" : "ArrowDown");
      await page.waitForFunction(prev => globalThis.tecos.screen().some(l => l.startsWith(" >") && l.trimEnd() !== prev),
        current, { timeout: 10000 });
    }
    assert.fail("RAM.ASM was not reachable");
  };
  const panels = () => page.waitForFunction(() => globalThis.tecos.screen().some(row => /^ >RAM\.ASM/.test(row)));
  // F3 is Commander's viewer. F4 and Enter on an .ASM file start TED.
  const check = async (k, expected, status = "Esc Back") => {
    await key(k);
    await seen(status);
    const rows = await screen(page);
    assert.deepEqual(rows.slice(0, 23), expected.slice(0, 23).map(l => l.slice(0, 40).trimEnd()), k);
    assert.match(rows[23], /F1 Help/);
  };
  try {
    await select();
    await check("F3", lines);
    await key("Escape");
    await page.waitForFunction(() => globalThis.tecos.screen().some(row => /^ >\S/.test(row)));
    await check("F4", lines, "^Q Quit");
    assert.match((await screen(page))[23], /^TED  RAM\.ASM +L1 C1 /);
    await key("F1");
    await seen("TED Help");
    await seen("^S Save");
    await key("Escape");
    await seen("Resident workspace");
    await key("Control+ArrowDown");
    await page.waitForFunction(() => !globalThis.tecos.screen()[0].includes("Resident workspace"));
    await key("Control+ArrowUp");
    await seen("Resident workspace");
    await page.keyboard.type(";proof ", { delay: 60 });
    await seen(";proof ; Resident");
    await key("Control+s");
    await seen("Saved");
    await key("Control+q");
    await panels();
    await key("F10");
    await page.waitForFunction(() => globalThis.tecos.screen().some(l => /^A:(WORK|TECOS-SRC)>\s*$/.test(l)));
    await page.waitForFunction(() => document.querySelector("[data-testid=saving]").textContent === "Saved");
    assert.equal(source(await storedImage(page, id)), ";proof " + original);
    await page.reload();
    await select(true);
    const saved = (";proof " + original).split(/\r?\n/);
    await check("F3", saved);
    await key("Escape");
    await panels();
    await check("Enter", saved, "^Q Quit");
    await key("Control+q");
    await panels();
    assert.deepEqual(errors, []);
  } catch (e) {
    console.log((await screen(page)).join("\n"));
    throw e;
  }
});

test("Commander shows the mark before the pointer in both panels", { timeout: 60_000 }, async t => {
  const image = await commanderCard();
  for (const name of ["WORK", "STORE"]) for (const file of ["ONE.TXT", "TWO.TXT"])
    disk(image, name).write(file, Buffer.from("TEXT\r\n\x1a"));
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const { page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "vdp", 40);
  await prompt(page);
  await type(page, "cmdr\n");
  // Rows 1 and 2 of the active panel: the gutter's two cells, then the name.
  const gutters = async (column, one, two) => {
    try {
      await page.waitForFunction(([x, want]) => globalThis.tecos.screen().slice(1, 3)
        .every((row, i) => row.slice(x).startsWith(want[i])), [column, [`${one}ONE.TXT`, `${two}TWO.TXT`]], { timeout: 10_000 });
    } catch (e) {
      throw new Error(`${one} and ${two} at column ${column}:\n${(await screen(page)).join("\n")}`, { cause: e });
    }
  };
  for (const column of [0, 20]) {
    await gutters(column, " >", "  ");
    await page.keyboard.press("Space");
    await gutters(column, "* ", " >"); // Space marks and moves down
    await page.keyboard.press("ArrowUp");
    await gutters(column, "*>", "  ");
    await page.keyboard.press("Tab");
  }
  assert.deepEqual(errors, []);
});

test("Commander's command line returns quietly after a drive change and TED, and holds output and errors", { timeout: 120_000 }, async t => {
  const image = await commanderCard();
  for (const name of ["WORK", "STORE"]) disk(image, name).write("ONE.TXT", Buffer.from("TEXT\r\n\x1a"));
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const { page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "vdp", 40);
  await prompt(page);
  await type(page, "cmdr\n");
  // Record every screen the page draws, so a passing [Press a key] or echo is seen.
  await page.evaluate(() => {
    globalThis.shownRows = new Set();
    const note = () => { for (const row of globalThis.tecos.screen()) globalThis.shownRows.add(row.trimEnd()); requestAnimationFrame(note); };
    note();
  });
  const rows = () => page.evaluate(() => { const all = [...globalThis.shownRows]; globalThis.shownRows.clear(); return all; });
  const seen = text => page.waitForFunction(s => globalThis.tecos.screen().some(row => row.includes(s)), text);
  const panels = async (pattern) => { await page.waitForFunction(p => globalThis.tecos.screen().some(row => new RegExp(p).test(row)), pattern); };
  const run = async (line) => { await page.keyboard.type(line, { delay: 60 }); await seen(">" + line); await rows(); await page.keyboard.press("Enter"); };
  const held = async (text) => { await seen("[Press a key]"); const shown = (await screen(page)).join("\n"); assert.ok(shown.includes(text) && !shown.includes("Working"), shown); await page.keyboard.press("Space"); };
  try {
    await panels("^.>ONE\\.TXT");
    await page.keyboard.press("Tab");
    await panels("^.{20}.>ONE\\.TXT");
    await run("C:");
    await seen("C:SYSTEM");
    await page.waitForFunction(() => /^C:>/.test(globalThis.tecos.screen()[22]));
    assert.ok(!(await rows()).some(row => /\[Press a key\]|SHELL|!/.test(row)), "C: from B: returns with no echo and no pause");
    await run("DIR *.COM"); // one screen, so the pager does not stop it
    await held("free on C:SYSTEM");
    await page.waitForFunction(() => /^C:>/.test(globalThis.tecos.screen()[22]));
    await run("TED B:ONE.TXT");
    await seen("^Q Quit");
    await page.keyboard.press("Control+q");
    await page.waitForFunction(() => /^C:>/.test(globalThis.tecos.screen()[22]));
    assert.ok(!(await rows()).some(row => row.includes("[Press a key]")), "TED returns with no pause");
    await run("NOPE");
    await held("not found");
    await page.waitForFunction(() => /^C:>/.test(globalThis.tecos.screen()[22]));
    assert.deepEqual(errors, []);
  } catch (e) {
    console.log((await screen(page)).join("\n"));
    throw e;
  }
});
