// TBUG's W with the console on the LCD, as the Workbench starts. TBUG shares
// the LCD with the console: TAS builds SAMPLE with MON3.SVC loaded, TBUG
// SAMPLE changes the greeting and W saves it, and Q gives the LCD back to the
// console. The changed program runs from the prompt and after a power cycle.
import { test } from "node:test";
import assert from "node:assert/strict";
import { card } from "../lib/page.mjs";
import { fromTecos } from "../lib/root.mjs";
import { isPrompt, lcdScreen, untilLcd } from "../lib/lcd.mjs";
import { open, serve } from "../lib/serve.mjs";

test("on the LCD console, TBUG's W saves an edited SAMPLE, and the console comes back after Q", { timeout: 240_000 }, async (t) => {
  const image = await card();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const url = `http://127.0.0.1:${server.address().port}/`;
  const { page, errors } = await open(browser, url, image, "lcd", "40");
  /** Wait for the prompt on the LCD, after a row holding HAS when given. */
  const prompt = (has = "", timeout = 60_000) =>
    untilLcd(page, (lines) => isPrompt(lines.at(-1)) && (!has || lines.some((line) => line.includes(has))), `the prompt after ${has}`, timeout);
  const lcd = (text, timeout = 15_000) => untilLcd(page, (lines) => lines.join("\n").includes(text), text, timeout);
  const type = async (text) => {
    await page.click("[data-testid=lcd]");
    await page.keyboard.type(text, { delay: 60 });
  };
  const key = async (name) => {
    await page.keyboard.press(name, { delay: 80 });
    await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  };
  /** SAMPLE's greeting: the row after the command that ran it. */
  const greeting = async () => {
    const lines = await lcdScreen(page);
    return lines[lines.findLastIndex((line) => /SAMPLE$/i.test(line)) + 1];
  };

  await prompt();
  assert.equal(await page.locator("[data-console]").getAttribute("data-console"), "lcd", "the console is on the LCD");
  await type("mon3.svc\n");
  await prompt("mon3.svc");
  await type("tas sample\n");
  await prompt("SAMPLE.COM written", 90_000);
  await type("sample\n");
  await prompt("Back to the prompt.");
  assert.equal(await greeting(), "Hello from Tecos.");

  await type("tbug sample\n");
  await lcd("0100>LD DE,HELLO", 30_000); // TBUG stops at the program's start.
  await key("l");
  await lcd("0100>START");
  await key("f");
  for (const ch of "HELLO") await key(ch);
  await key("Enter");
  await lcd("01A8>HELLO");
  await key("a");
  await lcd("01A8>48 65 6C 6C");
  await key("t");
  await lcd("01A8>H e l l o");
  await key("Enter");
  for (const ch of "Howdy") await key(ch);
  await key("Escape");
  await lcd("01A8 H o w d y");
  await key("w");
  await lcd("Save SAMPLE.COM? Y/N");
  await key("y");
  await lcd("Saved");
  await key("r");
  await lcd("PC>0100");
  await key("F5");
  await lcd("Program ended", 30_000);
  await key("q");
  await lcd("Quit TBUG? Y/N");
  await key("y");
  await prompt();

  await type("sample\n");
  await prompt("Back to the prompt.");
  assert.equal(await greeting(), "Howdy from Tecos.", "SAMPLE.COM holds the edit");

  await page.getByRole("button", { name: "Power cycle" }).click();
  await untilLcd(page, (lines) => lines.length > 0 && !lines.some((line) => /sample/i.test(line)) && isPrompt(lines.at(-1)), "the prompt after a power cycle");
  await type("sample\n");
  await prompt("Back to the prompt.");
  assert.equal(await greeting(), "Howdy from Tecos.", "the card keeps the edit through a power cycle");
  assert.deepEqual(errors, []);
});
