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
  const browser = await fromTecos("playwright").chromium.launch();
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

  const until = (test) => page.waitForFunction(test, null, { timeout: 60_000 });
  await page.getByTestId("lcd").click();
  await page.keyboard.type("con vdp 32\n", { delay: 85 });
  await until(() => globalThis.tecos.screen().some((row) => /^A:WORK>\s*$/.test(row)));
  await page.keyboard.type("c:\n", { delay: 85 });
  await until(() => globalThis.tecos.screen().some((row) => /^C:SYSTEM>\s*$/.test(row)));
  const press = (key) => page.keyboard.press(key, { delay: 100 });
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
    return rows[0]?.includes("TBUG DEBUG") && rows.some((row) => /CALL\s+INIT\b/.test(row));
  }).catch(async (error) => {
    throw new Error(`TBUG FLIGHT did not open:\n${(await page.evaluate(() => globalThis.tecos.screen())).join("\n")}`, { cause: error });
  });
  await untilLcd(page, (lines) => lines[0]?.includes("PC 0100"), "the program counter on the LCD");
  await press("Tab");
  await untilLcd(page, (lines) => /^[0-9A-F]{4} [0-9A-F]{4}/.test(lines[0]), "the top of the stack");
  assert.match((await page.evaluate(() => globalThis.tecos.screen()))[0], /TBUG DEBUG/);
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Stack"));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG DEBUG"));
  await press("Shift+Tab");
  await untilLcd(page, (lines) => lines[0]?.includes("PC 0100"), "main registers");
  await press("Control+Enter");
  await until(() => {
    const line = globalThis.tecos.screen().at(-1);
    return /PC +0100 +Cursor +01B4/.test(line);
  });
  await press("Escape");
  await until(() => globalThis.tecos.screen().at(-1)?.includes("Cursor 0100"));
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
  // Follow the same register both ways without running the program.
  await press("Control+Enter");
  await until(() => {
    const rows = globalThis.tecos.screen();
    return rows[0]?.includes("TBUG DEBUG") && rows.some(row => row.includes("CALL INIT")) && rows.at(-1)?.includes("0100");
  });
  await press("F3");
  await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
  await press("Shift+Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Memory"));
  // From Memory, Ctrl+E must open the document at the Code selection.
  await press("Control+e");
  await until(() => {
    const rows = globalThis.tecos.screen();
    return rows[0]?.includes("TBUG EDIT") && rows.some(row => row.includes("CALL INIT")) && rows[0].includes("Esc to Debug");
  });
  // FRAME and CALL FLY share an address. The selected row must
  // still change, and moving back must restore the original listing.
  await until(() => {
    const rows = globalThis.tecos.screen();
    return rows.at(-1).includes("Cursor 0100") && !rows.some(row => row.includes("Loading"));
  });
  const listing = await page.evaluate(() => globalThis.tecos.screen());
  for (const [key, row] of [["ArrowDown", 2], ["ArrowDown", 3], ["ArrowUp", 2], ["ArrowUp", 1]]) {
    await press(key);
    await page.waitForFunction(i => {
      const rows = globalThis.tecos.screen();
      return rows[i].includes(">") && rows.at(-1).includes(i === 1 ? "Cursor 0100" : "Cursor 0103");
    }, row, { timeout: 10000 });
  }
  assert.deepEqual(await page.evaluate(() => globalThis.tecos.screen()), listing);
  // Esc cancels a draft. The listing has its own exit to the debugger.
  await press("Enter");
  await until(() => /^TBUG EDIT LINE +Esc cancel/.test(globalThis.tecos.screen()[0]));
  await press("Escape");
  await until(() => /^TBUG EDIT +FLIGHT +Esc to Debug/.test(globalThis.tecos.screen()[0]));
  await press("Escape");
  await until(() => {
    const rows = globalThis.tecos.screen();
    return /^TBUG DEBUG +FLIGHT/.test(rows[0]) && /PC +0100 +Cursor +0100/.test(rows.at(-1));
  });
  // Stop away from entry so an accidental restart is visible too.
  await press("F7");
  const stopped = await untilLcd(page, lines => lines[0]?.includes("PC 0103"), "return from INIT");
  for (const key of ["F5", "F6", "F7", "F8"]) {
    await press("F3");
    await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
    await press("Control+" + key);
    await until(() => {
      const rows = globalThis.tecos.screen();
      return rows[0]?.includes("TBUG DEBUG") && /PC +0103.*Cursor +0103/i.test(rows.at(-1));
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
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG DEBUG"));
  await press("Shift+Tab");
  await untilLcd(page, lines => /^[0-9A-F]{4} [0-9A-F]{4}/.test(lines[0]), "stack after empty watches");
  await press("F3");
  await until(() => globalThis.tecos.screen()[0]?.includes("Stack"));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG DEBUG"));
  await press("Shift+Tab");
  await untilLcd(page, lines => lines[0]?.includes("PC 0103"), "the main registers");
  await press("F1");
  await until(() => globalThis.tecos.screen().some(row => row.includes("Watches")));
  await press("ArrowDown");
  await page.waitForTimeout(350);
  await press("Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Registers"));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG DEBUG"));
  await press("Control+F1");
  await until(() => globalThis.tecos.screen().some(row => row.includes("Keyboard")));
  await until(() => globalThis.tecos.screen().some(row => row.includes("Ctrl+Enter to code")));
  await until(() => globalThis.tecos.screen().some(row => row.includes("Shift+Enter memory")));
  await press("Escape");
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG DEBUG"));
  await press("Control+l");
  await until(() => globalThis.tecos.screen()[0]?.includes("Labels"));
  assert.deepEqual(await lcdScreen(page), stopped, "direct navigation preserves the LCD");
  // SAVED is a three-byte buffer for the IM 1 vector. Select it
  // by name so this check survives changes to the example's layout.
  for (let i = 0; i < 20; i++) {
    const rows = await page.evaluate(() => globalThis.tecos.screen());
    if (rows.some(row => />.*SAVED/i.test(row))) break;
    assert.ok(i < 19, rows.join("\n"));
    await press("ArrowDown");
    await page.waitForTimeout(300);
  }
  await press("Space");
  await untilLcd(page, lines => /^SAVED +[0-9A-F]{2}( [0-9A-F]{2}){2} *$/i.test(lines[0]), "three bytes at SAVED");
  await press("F3");
  await until(() => globalThis.tecos.screen()[0]?.includes("Watches"));
  await press("Shift+Enter");
  await until(() => globalThis.tecos.screen()[0]?.includes("Memory"));
  await press("Control+F5");
  await until(() => globalThis.tecos.screen()[0]?.includes("TBUG DEBUG"));
  for (let run = 0; run < 2; run++) {
    await press("F5");
    await flying();
    await press("q");
    await until(() => globalThis.tecos.screen().some(row => row.includes("Program ended")));
    await until(() => globalThis.tecos.screen().some(row => row.includes("Fn+5 restart")));
  }
  assert.deepEqual(errors, []);
});
