import { test } from "node:test";
import assert from "node:assert/strict";
import { card } from "./lib/assets.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";

test("the Commander strip opens help and the command line and sends F10 to the guest", { timeout: 120_000 }, async (t) => {
  const image = await card();
  const server = await serve();
  const { chromium } = fromTecos("playwright");
  const browser = await chromium.launch();
  t.after(async () => { await browser.close(); await new Promise((resolve) => server.close(resolve)); });

  const { page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "lcd", 40, {
    contextOptions: { viewport: { width: 390, height: 844 }, hasTouch: true },
  });
  const lcd = page.getByTestId("lcd");
  const waitForLcd = (text) => page.waitForFunction((s) => document.querySelector('[data-testid="lcd"]').textContent.includes(s), text);
  await waitForLcd("A:SYSTEM>");
  await lcd.click();
  await page.keyboard.type("cmdr\n");
  await waitForLcd("→A:SYSTEM     B:WORK");
  await waitForLcd("STARTUP.CMD");

  await lcd.tap();
  const pad = page.getByTestId("touchkeys");
  const tap = (key) => pad.locator('[data-key="' + key + '"]').tap();
  assert.equal(await pad.locator("button").count(), 24);
  assert.ok(await pad.evaluate(el => el.scrollWidth <= el.clientWidth));
  await tap("F1");
  await waitForLcd("F3 View");
  await tap("Escape");
  await waitForLcd("STARTUP.CMD");
  await tap("Shift");
  assert.equal(await pad.locator('[data-key="Shift"]').getAttribute("aria-pressed"), "true");
  await tap("Control");
  assert.equal(await pad.locator('[data-key="Shift"]').getAttribute("aria-pressed"), "false");
  await tap("Enter");
  await waitForLcd("Enter yes  Esc no");
  assert.equal(await pad.locator('[data-key="Control"]').getAttribute("aria-pressed"), "false");
  assert.ok(await page.locator("textarea.phonekeys").evaluate(el => el === document.activeElement));
  await tap("Escape");
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("Enter yes  Esc no"));
  await waitForLcd("STARTUP.CMD");
  await tap("F10");
  await waitForLcd("A:SYSTEM>");
  await lcd.click();
  await page.keyboard.type("cmdr\n");
  await waitForLcd("STARTUP.CMD");

  await page.getByText("Commander keys", { exact: true }).click();
  const keys = page.getByRole("group", { name: "Commander key strip" });
  const help = keys.getByRole("button", { name: "F1 Help" });
  await help.press("Enter");
  await waitForLcd("F3 View");
  assert.equal(await help.evaluate((button) => document.activeElement === button), true);
  await lcd.click();
  await page.keyboard.press("ArrowDown");
  await waitForLcd("F10 Exit");
  await page.keyboard.press("Escape");
  await waitForLcd("→A:SYSTEM     B:WORK");
  await waitForLcd("STARTUP.CMD");

  await page.keyboard.press("Control+Enter");
  await waitForLcd("Enter yes  Esc no");
  await page.keyboard.press("Escape");
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("Enter yes  Esc no"));

  const command = keys.getByRole("button", { name: "Ctrl+Enter Command" });
  await command.tap();
  await waitForLcd("Enter yes  Esc no");
  assert.equal(await page.locator("textarea.phonekeys").evaluate((field) => document.activeElement === field), true);
  await page.getByTestId("touchkeys").getByRole("button", { name: "Esc", exact: true }).tap();
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("Enter yes  Esc no"));
  await keys.getByRole("button", { name: "F10 Quit" }).click();
  await waitForLcd("A:SYSTEM>");
  assert.equal(await page.locator("[data-console]").evaluate((machine) => document.activeElement === machine), true);
  assert.deepEqual(errors, []);
});
