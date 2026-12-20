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
  await page.keyboard.type("tc\n");
  await page.waitForFunction(() => {
    const text = document.querySelector('[data-testid="lcd"]').textContent;
    return text.includes("A:SYSTEM") && !text.includes("A:SYSTEM>");
  });
  const panel = await lcd.textContent();

  await page.getByText("Commander keys", { exact: true }).click();
  const keys = page.getByRole("group", { name: "Tec Commander key strip" });
  const help = keys.getByRole("button", { name: "F1 Help" });
  await help.press("Enter");
  await waitForLcd("F3 View");
  assert.equal(await help.evaluate((button) => document.activeElement === button), true);
  await lcd.click();
  await page.keyboard.press("ArrowDown");
  await waitForLcd("F7 Volume picker");
  await page.keyboard.press("Escape");
  await waitForLcd(panel);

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
