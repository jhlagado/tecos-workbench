import assert from "node:assert/strict";
import { test } from "node:test";
import { web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { serve } from "./lib/serve.mjs";
import { go, prompt, startOnVdp } from "./lib/workbench.mjs";

test("Tecos books opens separately and leaves the running emulator in place", async (t) => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage();
  const books = "https://tec-os.org/";
  await page.context().route(books, (route) => route.fulfill({ body: "Books" }));
  await startOnVdp(page);
  await page.goto(`http://127.0.0.1:${server.address().port}/#/emulator`);
  await prompt(page);
  const machine = await page.evaluateHandle(() => globalThis.tecos);
  const link = page.getByRole("link", { name: /Tecos books/ });
  assert.equal(await link.getAttribute("href"), books);
  for (const width of [1280, 320]) {
    await page.setViewportSize({ width, height: 720 });
    const box = await link.boundingBox();
    assert.ok(box && box.x >= 0 && box.x + box.width <= width);
    const [tab] = await Promise.all([page.waitForEvent("popup"), link.click()]);
    await tab.waitForURL(books);
    assert.equal(await tab.evaluate(() => window.opener), null);
    await tab.close();
    assert.ok(await page.evaluate((original) => globalThis.tecos === original, machine));
    await prompt(page);
  }
  await go(page, "/");
  await page.getByRole("link", { name: "Emulator", exact: true }).waitFor();
  assert.ok(await link.isVisible());
});
