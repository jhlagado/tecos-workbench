// The check after publication: the starter card that Cards creates boots to
// its prompt with TBUG and FLIGHT on SYSTEM and an empty WORK, and TBUG opens
// FLIGHT at its first instruction on the VDP.

import { test } from "node:test";
import assert from "node:assert/strict";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { DIST, web } from "./lib/assets.mjs";
import { isPrompt, lcdScreen, untilLcd } from "./lib/lcd.mjs";
import { fromTecos } from "./lib/root.mjs";
import { LIBRARY, serve } from "./lib/serve.mjs";
import { storedImage } from "./lib/workbench.mjs";

const TBUG = ["TBUG.SVC", "TBUG_ED.SVC", "TBUG_OV1.SVC", "TBUG_OV2.SVC", "TBUG_OV3.SVC", "TBUG_OV4.SVC",
  "TBUG_DBG.SVC", "TBUG_CMT.SVC", "TBUG_DSK.SVC", "TBUG_SAV.SVC", "TBUG.HLP", "FLIGHT.COM", "FLIGHT.TBG",
  "TBLIST.COM", "TBLIST.TBG", "TBNOTE.COM", "TBNOTE.TBG"];

/** The only card's id in a library that began empty. */
const onlyCard = (page) =>
  page.evaluate((name) => new Promise((ok, no) => {
    const open = indexedDB.open(name);
    open.onerror = () => no(open.error);
    open.onsuccess = () => {
      const keys = open.result.transaction("cards").objectStore("cards").getAllKeys();
      keys.onerror = () => (open.result.close(), no(keys.error));
      keys.onsuccess = () => (open.result.close(), keys.result.length === 1 ? ok(keys.result[0]) : no(new Error(`${keys.result.length} cards`)));
    };
  }), LIBRARY);

test("Create starter card reaches the prompt and TBUG opens FLIGHT", { timeout: 180_000 }, async (t) => {
  // tools/publish.mjs gives the staged site, so the files tested are the files published.
  if (!process.env.RELEASE_SITE) web();
  const server = await serve({ directory: process.env.RELEASE_SITE || DIST });
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch({ args: ["--js-flags=--optimize-for-size", "--disable-gpu"] });
  t.after(() => browser.close());
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.goto(`http://127.0.0.1:${server.address().port}/#/`);
  await page.getByRole("button", { name: "Create starter card", exact: true }).click();
  await page.waitForURL("**/#/emulator", { timeout: 90_000 });
  await untilLcd(page, (lines) => isPrompt(lines.at(-1)), "the shell prompt");

  const image = await storedImage(page, await onlyCard(page));
  const files = (label) => {
    const v = findVolume(parseContainer(image), label);
    return new CpmVolume(volumePayload(image, v), v.g).list().map((file) => file.name);
  };
  const system = files("SYSTEM");
  assert.deepEqual(TBUG.filter((name) => !system.includes(name)), [], "missing from SYSTEM");
  assert.deepEqual(files("WORK"), []);

  const until = (test) => page.waitForFunction(test, null, { timeout: 30_000 }).catch(async error => {
    const rows = await page.evaluate(() => globalThis.tecos.screen());
    throw new Error([test, ...rows].join("\n"), { cause: error });
  });
  await page.getByTestId("lcd").click();
  await page.keyboard.type("con vdp 32\n", { delay: 85 });
  await until(() => globalThis.tecos.screen().some((row) => /^A:WORK>\s*$/.test(row)));
  await page.keyboard.type("c:\n", { delay: 85 });
  await until(() => globalThis.tecos.screen().some((row) => /^C:SYSTEM>\s*$/.test(row)));
  // Allow the matrix to see the release between successive Enter chords.
  const press = async (key) => {
    await page.keyboard.press(key, { delay: 100 });
    await page.waitForTimeout(160);
  };
  const prompt = () => until(() => globalThis.tecos.screen().some(row => /^C:SYSTEM>\s*$/.test(row)));
  await page.keyboard.type("tbnote\n", { delay: 85 });
  await until(() => globalThis.tecos.screen().some(row => row.includes("C read comments")));
  await press("c");
  await until(() => globalThis.tecos.screen().some(row => row.includes("5 and 1")));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG list"));
  await press("Escape");
  await prompt();
  await page.keyboard.type("tblist\n", { delay: 85 });
  await until(() => globalThis.tecos.screen()[0]?.includes("stop 1"));
  // The stop waits for the launch Enter to be released on the matrix.
  // Leave a gap before pressing the same key to resume.
  await page.waitForTimeout(400);
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("stop 2"));
  await press("Escape");
  await prompt();
  const flying = () => until(() => globalThis.tecos.screen()[0]?.includes("QUIT"));
  await page.keyboard.type("flight\n", { delay: 85 });
  await flying();
  await press("q");
  await prompt();
  await page.keyboard.type("tbug flight\n", { delay: 85 });
  await until(() => {
    const rows = globalThis.tecos.screen();
    return rows[0]?.includes("DEBUG") && rows.some((row) => /CALL\s+INIT\b/.test(row));
  }).catch(async (error) => {
    throw new Error(`TBUG FLIGHT did not open:\n${(await page.evaluate(() => globalThis.tecos.screen())).join("\n")}`, { cause: error });
  });
  const code = await page.evaluate(() => globalThis.tecos.screen().join("\n"));
  for (const operand of ["IM1VEC", "IM1DST", "OPJP", "VDPSTAT", "VDPCTRL"]) {
    assert(code.includes(operand), code);
  }
  await untilLcd(page, (lines) => lines[0]?.includes("PC 0100"), "the program counter on the LCD");
  await press("Tab");
  await untilLcd(page, (lines) => /^[0-9A-F]{4} [0-9A-F]{4}/.test(lines[0]), "the top of the stack");
  assert.match((await page.evaluate(() => globalThis.tecos.screen()))[0], /DEBUG/);
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Stack"));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("DEBUG"));
  await press("Shift+Tab");
  await untilLcd(page, (lines) => lines[0]?.includes("PC 0100"), "main registers");
  await press("Control+Enter");
  await until(() => {
    const line = globalThis.tecos.screen().at(-1);
    return /PC +0100 +Cursor +0220/.test(line);
  });
  await press("Escape");
  await until(() => globalThis.tecos.screen().at(-1)?.includes("Cursor 0100"));
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
  // Follow the same register both ways without running the program.
  await press("Control+Enter");
  await until(() => {
    const rows = globalThis.tecos.screen();
    return rows[0]?.includes("DEBUG") && rows.some(row => row.includes("CALL INIT")) && rows.at(-1)?.includes("0100");
  });
  await page.waitForTimeout(1200);
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
  await page.waitForTimeout(350);
  await press("Shift+Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Memory"));
  // Fn+4 opens the document at the Code selection even from Memory.
  await press("F4");
  await until(() => {
    const rows = globalThis.tecos.screen();
    return /^EDIT +FLIGHT/.test(rows[0]) && /CALL INIT/.test(rows[1]) &&
      /Cursor 0100/.test(rows.at(-1)) && /CALL FLY/.test(rows[3]);
  });
  await page.waitForTimeout(600);
  const listing = await page.evaluate(() => globalThis.tecos.screen().slice(1, 5));
  assert(!listing.some(row => row.includes(">")));
  // Colour glyphs in labels do not appear in the plain text snapshot.
  // Check that both rows at 0103 lead to the instruction at 0106.
  for (const [key, address] of [
    ["ArrowDown", "0103"], ["ArrowDown", "0103"], ["ArrowDown", "0106"],
    ["ArrowUp", "0103"], ["ArrowUp", "0103"], ["ArrowUp", "0100"],
  ]) {
    await page.keyboard.press(key, { delay: 40 });
    await page.waitForTimeout(300);
    await page.waitForFunction(a => globalThis.tecos.screen()[23].includes("Cursor " + a), address,
      { timeout: 5000 }).catch(async error => {
        throw new Error([key, address, ...await page.evaluate(() => globalThis.tecos.screen())].join("\n"), { cause: error });
      });
  }
  await press("z");
  await until(() => /ZCALL INIT/i.test(globalThis.tecos.screen()[1]));
  await press("Escape");
  await page.waitForFunction(rows => rows.every(
    (line, i) => globalThis.tecos.screen()[i + 1] === line), listing, { timeout: 5000 }).catch(async error => {
    throw new Error(["Before typing", ...listing, "After Escape", ...await page.evaluate(() => globalThis.tecos.screen())].join("\n"), { cause: error });
  });
  await press("Enter");
  await press("j");
  await press("Tab");
  await until(() => /JP/i.test(globalThis.tecos.screen()[2]));
  await press("Escape");
  await until(() => /CALL FLY/.test(globalThis.tecos.screen()[3]));
  await press("Escape");
  await until(() => /^EDIT/.test(globalThis.tecos.screen()[0]));
  // One keydown must move several instructions. Workbench suppresses
  // host repeats so this exercises the editor's matrix countdown.
  await page.waitForTimeout(500);
  await page.keyboard.down("ArrowDown");
  try {
    await until(() => /Cursor 01(06|08|09|0C)/.test(globalThis.tecos.screen()[23]));
  } finally {
    await page.keyboard.up("ArrowDown");
  }
  await page.waitForTimeout(250);
  await page.keyboard.down("ArrowUp");
  try {
    await until(() => /Cursor 0100/.test(globalThis.tecos.screen()[23]));
  } finally {
    await page.keyboard.up("ArrowUp");
  }
  await page.waitForTimeout(300);
  await press("Control+q");
  // Holding Up may reach the ORG row above CALL INIT. It has no
  // instruction address. Return to the PC without executing anything.
  await until(() => /^DEBUG +FLIGHT/.test(globalThis.tecos.screen()[0]));
  await page.waitForTimeout(800);
  await press("Control+F5");
  await until(() => {
    const rows = globalThis.tecos.screen();
    return /^DEBUG +FLIGHT/.test(rows[0]) && /PC +0100 +Cursor +0100/.test(rows.at(-1));
  });
  // Stop away from entry so an accidental restart is visible too.
  await page.waitForTimeout(750);
  await press("F7");
  const stopped = await untilLcd(page, lines => lines[0]?.includes("PC 0103"), "return from INIT");
  for (const key of ["F5", "F6", "F7", "F8"]) {
    await press("Enter");
    await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
    await press("Control+" + key);
    await until(() => {
      const rows = globalThis.tecos.screen();
      return rows[0]?.includes("DEBUG") && /PC +0103.*Cursor +0103/i.test(rows.at(-1));
    });
    assert.deepEqual(await lcdScreen(page), stopped, key + " with Ctrl preserves the stopped registers");
  }
  // Empty watches remain available on both displays.
  await press("Shift+Tab");
  await untilLcd(page, lines => lines.some(row => /no watches/i.test(row)), "empty watches");
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Watches"));
  await until(() => globalThis.tecos.screen().some(row => /no watches/i.test(row)));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("DEBUG"));
  await press("Shift+Tab");
  await untilLcd(page, lines => /^[0-9A-F]{4} [0-9A-F]{4}/.test(lines[0]), "stack after empty watches");
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Stack"));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("DEBUG"));
  await press("Shift+Tab");
  await untilLcd(page, lines => lines[0]?.includes("PC 0103"), "the main registers");
  await press("F1");
  await until(() => globalThis.tecos.screen().some(row => row.includes("Watches")));
  await press("ArrowDown");
  await page.waitForTimeout(350);
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("DEBUG"));
  await press("Control+F1");
  await until(() => globalThis.tecos.screen().some(row => row.includes("Keyboard")));
  await until(() => globalThis.tecos.screen().some(row => row.includes("Ctrl+Enter to code")));
  await until(() => globalThis.tecos.screen().some(row => row.includes("Shift+Enter memory")));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("DEBUG"));
  await press("Control+l");
  await until(() => globalThis.tecos.screen()[0]?.includes("Labels"));
  assert.deepEqual(await lcdScreen(page), stopped, "direct navigation preserves the LCD");
  // SAVED is a three-byte buffer for the IM 1 vector. Select it
  // by name so this check survives changes to the example's layout.
  for (let i = 0; i < 64; i++) {
    const rows = await page.evaluate(() => globalThis.tecos.screen());
    if (rows.some(row => />.*SAVED/i.test(row))) break;
    assert.ok(i < 63, rows.join("\n"));
    await press("ArrowDown");
    await page.waitForTimeout(300);
  }
  await press("Space");
  await untilLcd(page, lines => /^SAVED +[0-9A-F]{2}( [0-9A-F]{2}){2} *$/i.test(lines[0]), "three bytes at SAVED");
  await press("Control+w");
  await until(() => globalThis.tecos.screen()[0]?.includes("Watches"));
  await page.waitForTimeout(350);
  await press("Shift+Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Memory"));
  await press("Control+F5");
  await until(() => globalThis.tecos.screen()[0]?.includes("DEBUG"));
  for (let run = 0; run < 2; run++) {
    await press("F5");
    await flying();
    await press("q");
    await until(() => globalThis.tecos.screen().some(row => row.includes("Program ended")));
    await until(() => globalThis.tecos.screen().some(row => row.includes("Fn+5 restart")));
  }
  assert.deepEqual(errors, []);
});
