// TBUG's W saves the program over its own COM file (TBUG a8e6b7a, starter
// card 39). With MON3.SVC loaded beside the shell and VDP.SVC, TAS builds
// SAMPLE and it says hello. TBUG SAMPLE changes the greeting in its Text
// view and W saves it before the run. The changed program then runs under
// TBUG, from the prompt, and again after a power cycle.
import { test } from "node:test";
import assert from "node:assert/strict";
import { card } from "../lib/page.mjs";
import { fromTecos } from "../lib/root.mjs";
import { open, serve } from "../lib/serve.mjs";

test("TBUG's W saves an edited SAMPLE over SAMPLE.COM, and the edit stays through a power cycle", { timeout: 180_000 }, async (t) => {
  const image = await card();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const url = `http://127.0.0.1:${server.address().port}/`;
  const { page, errors } = await open(browser, url, image, "vdp", "40");
  const screen = () => page.evaluate(() => globalThis.tecos.screen().filter((line) => line.trim()));
  const lcdText = () => page.locator("[data-testid=lcd]").textContent();
  /** Wait for the prompt, after a line holding HAS when given. */
  const prompt = (has = "", timeout = 30000) => page.waitForFunction((has) => {
    const lines = globalThis.tecos.screen().filter((line) => line.trim());
    return /^A(:[A-Z0-9]+)?>\s*$/.test(lines.at(-1) ?? "") && (!has || lines.some((line) => line.includes(has)));
  }, has, { timeout }).catch(async (e) => { throw new Error(`prompt after ${has}:\n${(await screen()).join("\n")}`, { cause: e }); });
  const lcd = (text, timeout = 15000) => page.waitForFunction((s) => document.querySelector("[data-testid=lcd]").textContent.includes(s), text, { timeout })
    .catch(async (e) => { throw new Error(`LCD for ${text}: ${JSON.stringify(await lcdText())}`, { cause: e }); });
  const type = async (text) => {
    await page.click("[data-testid=vdp]");
    await page.keyboard.type(text, { delay: 60 });
  };
  const key = async (name) => {
    await page.keyboard.press(name, { delay: 80 });
    await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  };
  /** SAMPLE's output, from the command line that ran it up to its last line. */
  const greeting = async () => {
    const lines = await screen();
    const run = lines.findLastIndex((line) => /SAMPLE$/i.test(line));
    return lines.slice(run + 1, run + 2)[0];
  };

  await prompt();
  await type("mon3.svc\n");
  await prompt("mon3.svc");
  await type("tas sample\n");
  await prompt("SAMPLE.COM written", 60000);
  await type("sample\n");
  await prompt("Back to the prompt.");
  assert.equal(await greeting(), "Hello from Tecos.");

  await type("tbug sample\n");
  await page.waitForFunction(() => /PC[ >]0100|0100>/.test(document.querySelector("[data-testid=lcd]").textContent), null, { timeout: 20000 });
  await page.locator("[data-testid=lcd]").click();
  await key("l"); // Labels, from SAMPLE.TBG.
  await lcd("0100>START");
  await key("f"); // F finds a label by its start.
  for (const ch of "HELLO") await key(ch);
  await key("Enter");
  await lcd("01A8>HELLO");
  await key("a"); // A: its bytes.
  await lcd("01A8>48 65 6C 6C");
  await key("t"); // T: as text.
  await lcd("01A8>H e l l o");
  await key("Enter"); // Enter types text.
  for (const ch of "Howdy") await key(ch);
  await key("Escape");
  await lcd("01A8 H o w d y");
  await key("w"); // W, before the run, so SAMPLE's variables are as assembled.
  await lcd("Save SAMPLE.COM? Y/N");
  await key("y");
  await lcd("Saved");
  await key("r");
  await lcd("PC>0100");
  await key("F5"); // Run.
  await lcd("Program ended", 30000);
  assert.ok((await screen()).includes("Howdy from Tecos."), "the edit runs under TBUG");
  await key("q");
  await lcd("Quit TBUG? Y/N");
  await key("y");
  await prompt();

  await type("sample\n");
  await prompt("Back to the prompt.");
  assert.equal(await greeting(), "Howdy from Tecos.", "SAMPLE.COM holds the edit");

  await page.getByRole("button", { name: "Power cycle" }).click();
  await page.waitForFunction(() => {
    const lines = globalThis.tecos.screen().filter((line) => line.trim());
    return lines.length && !lines.some((line) => /sample/i.test(line)) && /^A(:[A-Z0-9]+)?>\s*$/.test(lines.at(-1));
  }, null, { timeout: 30000 });
  await type("sample\n");
  await prompt("Back to the prompt.");
  assert.equal(await greeting(), "Howdy from Tecos.", "the card keeps the edit through a power cycle");
  assert.deepEqual(errors, []);
});
