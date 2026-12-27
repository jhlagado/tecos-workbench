import { test } from "node:test";
import assert from "node:assert/strict";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { card } from "./lib/assets.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";

test("Commander handles modified F5, F8, help, commands and exit from the keyboard and touch controls", { timeout: 120_000 }, async (t) => {
  const image = await card();
  const work = findVolume(parseContainer(image), "WORK");
  new CpmVolume(volumePayload(image, work), work.g).write("STARTUP.CMD", Buffer.from("DIR\r\n\x1a"));
  const server = await serve();
  const { chromium } = fromTecos("playwright");
  const browser = await chromium.launch();
  t.after(async () => { await browser.close(); await new Promise((resolve) => server.close(resolve)); });

  const { page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "lcd", 40, {
    contextOptions: { viewport: { width: 390, height: 844 }, hasTouch: true },
  });
  const lcd = page.getByTestId("lcd");
  const waitForLcd = (text) => page.waitForFunction((s) => document.querySelector('[data-testid="lcd"]').textContent.includes(s), text);
  await waitForLcd("A:WORK>");
  await lcd.click();
  await page.keyboard.type("cmdr\n");
  await waitForLcd("→A:WORK");
  await waitForLcd("B:STORE");
  await waitForLcd("STARTUP.CMD");

  await lcd.tap();
  const pad = page.getByTestId("touchkeys");
  const tap = (key) => pad.locator('[data-key="' + key + '"]').tap();
  assert.equal(await pad.locator("button").count(), 24);
  assert.ok(await pad.evaluate(el => el.scrollWidth <= el.clientWidth));
  for (const [modifier, field] of [["Control", "to   STARTUP.CMD_"], ["Shift", "to   _"]]) {
    await tap(modifier);
    await tap("F5");
    await waitForLcd(field);
    await tap("Escape");
    await waitForLcd("Cancelled");
  }
  await tap("F8");
  await waitForLcd("Delete STARTUP.CMD");
  await waitForLcd("Enter yes  Esc no");
  await tap("Escape");
  await waitForLcd("Cancelled");
  await tap("F1");
  await waitForLcd("F3 View");
  await tap("Escape");
  await waitForLcd("STARTUP.CMD");
  for (const mode of ["F3", "F4"]) {
    await tap(mode);
    await waitForLcd("Esc Back");
    await page.keyboard.press("Control+q");
    await tap("F10");
    await tap("F1");
    await waitForLcd(mode === "F3" ? "Page" : "Enter Save");
    await tap("Escape");
    await waitForLcd("DIR");
    await tap("Escape");
    await waitForLcd("STARTUP.CMD");
  }
  await tap("Shift");
  assert.equal(await pad.locator('[data-key="Shift"]').getAttribute("aria-pressed"), "true");
  await tap("Control");
  assert.equal(await pad.locator('[data-key="Shift"]').getAttribute("aria-pressed"), "true");
  await tap("Shift");
  assert.equal(await pad.locator('[data-key="Shift"]').getAttribute("aria-pressed"), "false");
  await tap("Enter");
  await waitForLcd("A:>");
  assert.equal(await pad.locator('[data-key="Control"]').getAttribute("aria-pressed"), "false");
  assert.ok(await page.locator("textarea.phonekeys").evaluate(el => el === document.activeElement));
  await tap("Escape");
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("A:>"));
  await waitForLcd("STARTUP.CMD");
  await tap("F10");
  await waitForLcd("A:WORK>");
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
  await waitForLcd("F10 Quit");
  await page.keyboard.press("Escape");
  await waitForLcd("→A:WORK");
  await waitForLcd("B:STORE");
  await waitForLcd("STARTUP.CMD");

  for (const [modifier, field] of [["Control", "to   STARTUP.CMD_"], ["Shift", "to   _"]]) {
    await page.keyboard.press(modifier + "+F5");
    await waitForLcd(field);
    await page.keyboard.press("Escape");
    await waitForLcd("Cancelled");
  }
  await page.keyboard.press("Control+Enter");
  await waitForLcd("A:>");
  await page.keyboard.press("Escape");
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("A:>"));

  const command = keys.getByRole("button", { name: "Ctrl+Enter Command" });
  await lcd.tap();
  await tap("Control");
  await keys.getByRole("button", { name: "F5 Copy" }).tap();
  await waitForLcd("to   STARTUP.CMD_");
  await tap("Escape");
  await waitForLcd("Cancelled");
  await tap("Shift");
  await command.tap();
  await waitForLcd("A:>");
  assert.equal(await page.locator("textarea.phonekeys").evaluate((field) => document.activeElement === field), true);
  await page.getByTestId("touchkeys").getByRole("button", { name: "Esc", exact: true }).tap();
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("A:>"));
  await keys.getByRole("button", { name: "F10 Quit" }).click();
  await waitForLcd("A:WORK>");
  assert.equal(await page.locator("[data-console]").evaluate((machine) => document.activeElement === machine), true);
  assert.deepEqual(errors, []);
});
