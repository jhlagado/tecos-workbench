import { test } from "node:test";
import assert from "node:assert/strict";
import { readdirSync } from "node:fs";
import { DIST, web } from "./lib/assets.mjs";
import { fromTecos } from "./lib/root.mjs";
import { serve } from "./lib/serve.mjs";
import { isPrompt, untilLcd } from "./lib/lcd.mjs";

test("every experiment card starts directly from Cards without a download", async (t) => {
  if (!process.env.RELEASE_SITE) web();
  const directory = process.env.RELEASE_SITE || DIST;
  const images = readdirSync(directory, { recursive: true }).filter(name => /\.img$/i.test(name));
  const cards = { "tbug-acb58566.img": "TBUG" };
  assert.deepEqual(images.sort(), Object.keys(cards).sort(), "Each image needs a direct launch test");
  const server = await serve({ directory });
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  for (const [image, name] of Object.entries(cards)) {
    const page = await browser.newPage();
    const downloads = [];
    page.on("download", file => downloads.push(file.suggestedFilename()));
    await page.goto(`http://127.0.0.1:${server.address().port}/#/`);
    await page.getByRole("button", { name: `Create ${name} card`, exact: true }).click();
    await page.waitForURL("**/#/emulator");
    await untilLcd(page, lines => isPrompt(lines.at(-1)), "the shell prompt");
    assert.equal((await page.getByRole("button", { name: "Change card" }).textContent()).trim(), name);
    assert.ok(server.asked.includes("/" + image));
    assert.deepEqual(downloads, []);
    await page.close();
  }
});
