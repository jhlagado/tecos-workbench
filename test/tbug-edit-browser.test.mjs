import { test } from "node:test";
import assert from "node:assert/strict";
import { DIST, web } from "./lib/assets.mjs";
import { isPrompt, untilLcd } from "./lib/lcd.mjs";
import { fromTecos } from "./lib/root.mjs";
import { serve } from "./lib/serve.mjs";

test("Edit, step, save and reopen FLIGHT on a fresh starter", { timeout: 240_000 }, async (t) => {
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
  const screen = () => page.evaluate(() => globalThis.tecos.screen());
  const expect = async (pattern, row) => {
    try {
      await page.waitForFunction(([source, r]) => {
        const rows = globalThis.tecos.screen();
        return new RegExp(source, "i").test(r === null ? rows.join("\n") : rows[r]);
      }, [pattern.source, row ?? null], { timeout: 30_000 });
    } catch (error) {
      throw new Error([pattern, ...(await screen())].join("\n"), { cause: error });
    }
  };
  const timed = async (key, pattern, row) => {
    const start = performance.now();
    await page.keyboard.press(key, { delay: 65 });
    await expect(pattern, row);
    console.log(key, pattern, Math.round(performance.now() - start), "ms");
    await page.waitForTimeout(350);
  };
  const open = async () => {
    await page.keyboard.type("tbug flight\n", { delay: 85 });
    await expect(/^DEBUG +FLIGHT/, 0);
    await page.waitForTimeout(900);
  };
  await open();
  await timed("F4", /Ctrl\+Q Debug/, 0);
  await timed("F1", /EDIT commands/, 0);
  await timed("Enter", /Find:/, 21);
  await page.keyboard.type("frame", { delay: 240 });
  await expect(/>FRAME/, 1);
  await timed("F1", /EDIT commands/, 0);
  await press("ArrowDown");
  await timed("Enter", /FRAME +->/);
  await page.keyboard.type("loopx", { delay: 180 });
  await timed("Enter", /JR +LOOPX/);
  await timed("Control+f", /Find:/, 21);
  await page.keyboard.type("0100", { delay: 200 });
  await expect(/Find: 0100/, 21);
  await timed("Enter", /Cursor 0100/, 23);
  await press("Control+Enter");
  await page.keyboard.type("inc ax", { delay: 210 });
  await expect(/INC AX/);
  await timed("ArrowDown", /Check instruction/, 22);
  await press("F3");
  await expect(/INC AX/);
  await press("Backspace");
  await timed("Control+q", /Edit resets the CPU/, 22);
  await timed("Enter", /^DEBUG +FLIGHT/, 0);
  await expect(/INC A/);
  await page.waitForTimeout(900);
  await timed("Control+s", /Project saved/);
  await page.waitForTimeout(900);
  await press("F8");
  await untilLcd(page, lines => lines[0]?.includes("PC 0101") && lines[1]?.includes("AF 01"), "INC A changed A");
  await timed("F9", /Restart from RAM/);
  await timed("Escape", /PC 0101/, 23);
  await timed("F9", /Restart from RAM/);
  await press("ArrowDown");
  await press("Enter");
  await expect(/PC 0100/, 23);
  await press("Control+q");
  await expect(/Quit TBUG/);
  await press("Enter");
  await prompt();
  await open();
  await expect(/INC A/);
  await expect(/JR +LOOPX/);
  assert.deepEqual(errors, []);
});
