import { test } from "node:test";
import assert from "node:assert/strict";
import { commanderCard, disk } from "./lib/commander.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";

test("Commander handles Ctrl and Shift with F3 to F6, F8, help, commands and exit from the keyboard and touch controls", { timeout: 120_000 }, async (t) => {
  const image = await commanderCard();
  disk(image, "WORK").write("STARTUP.CMD", Buffer.from("DIR\r\n\x1a"));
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
  async function names(send, cancel) {
    for (const key of ["F4", "F3", "F5", "F6"]) {
      for (const modifier of ["Control", "Shift"]) {
        const field = key === "F3" || key === "F4" ? "name " : "to   ";
        await send(modifier, key);
        if (key === "F4") await waitForLcd("Edit/New");
        await waitForLcd(field + (modifier === "Control" ? "STARTUP.CMD_" : "_"));
        await cancel();
        await lcd.filter({ hasText: "STARTUP.CMD", hasNotText: /Cancelled|Enter OK/ }).waitFor();
      }
    }
  }
  await names(async (modifier, key) => { await tap(modifier); await tap(key); }, () => tap("Escape"));
  await tap("F8");
  await waitForLcd("Delete STARTUP.CMD");
  await waitForLcd("Enter yes  Esc no");
  await tap("Escape");
  await waitForLcd("Cancelled");
  await tap("F1");
  await waitForLcd("Up/Down Scroll");
  await tap("Escape");
  await waitForLcd("STARTUP.CMD");
  // F3 views and Shift+F4 starts a draft, both in Commander.
  for (const mode of ["F3", "draft"]) {
    if (mode === "F3") await tap(mode);
    else {
      await tap("Shift");
      await tap("F4");
      await waitForLcd("name _");
      await page.keyboard.type("draft.txt\n");
    }
    await waitForLcd("Esc Back");
    await page.keyboard.press("Control+q");
    await tap("F10");
    await tap("F1");
    await waitForLcd("Up/Down Scroll");
    await waitForLcd("Esc Back");
    await waitForLcd(mode === "F3" ? "Arrows Move" : "Ctrl+S Save");
    await tap("Escape");
    if (mode === "F3") await waitForLcd("DIR");
    // Help has gone and the empty draft is back, its key hint still on the last row.
    else await page.waitForFunction(() => /^\s*Esc Back {5}F1 Help\s*$/.test(document.querySelector('[data-testid="lcd"]').textContent));
    await tap("Escape");
    await waitForLcd(mode === "F3" ? "Unchanged" : "Cancelled");
    await waitForLcd("STARTUP.CMD");
  }
  // F4 on an existing file starts TED. Its Quit returns to the panels.
  for (const quit of [() => tap("F10"), () => page.keyboard.press("Control+q")]) {
    await tap("F4");
    await waitForLcd("F1 Help");
    await waitForLcd("DIR");
    await tap("F1");
    await waitForLcd("TED Help");
    await tap("Escape");
    await waitForLcd("DIR");
    await quit();
    await lcd.filter({ hasText: /\uFFFCSTARTUP\.CMD +128/ }).waitFor(); // the cursor is on it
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
  await waitForLcd("Up/Down Scroll");
  assert.equal(await help.evaluate((button) => document.activeElement === button), true);
  await lcd.click();
  for (const row of [
    "F3 View", "F4 Edit", "(TED/BASIC)", "F5 Copy", "F6 Move", "F7 Volumes", "F8 Delete",
    "F9 Menu", "In it: Enter Run", "Ctrl+Enter Edit", "Tab Volume or SYSTEM", "F9 Info", "F10 Quit",
    "Ctrl: selected name", "Ctrl+F3 View by name", "Ctrl+F4 Edit by name", "Ctrl+F5 Copy as", "Ctrl+F6 Move as",
    "Shift: blank name", "Shift+F3 View file", "Shift+F4 Edit or new", "Shift+F5 Copy as", "Shift+F6 Move as",
  ]) {
    await page.keyboard.press("ArrowDown");
    await waitForLcd(row);
  }
  await page.keyboard.press("ArrowUp");
  await waitForLcd("Shift: blank name");
  await page.keyboard.press("Escape");
  await waitForLcd("→A:WORK");
  await waitForLcd("B:STORE");
  await waitForLcd("STARTUP.CMD");

  const named = [["F3", "View by name"], ["F4", "Edit by name"], ["F5", "Copy as"], ["F6", "Move as"]];
  for (const [key, label] of named) {
    const button = keys.getByRole("button", { name: "Ctrl+" + key + " " + label, exact: true });
    if (key === "F4") await tap("Shift");
    await button.tap();
    await waitForLcd((key === "F3" || key === "F4" ? "name " : "to   ") + "STARTUP.CMD_");
    await tap("Escape");
    await lcd.filter({ hasText: "STARTUP.CMD", hasNotText: /Cancelled|Enter OK/ }).waitFor();
  }
  await lcd.click();
  await names((modifier, key) => page.keyboard.press(modifier + "+" + key), () => page.keyboard.press("Escape"));
  await page.keyboard.press("Control+Enter");
  await waitForLcd("A:>");
  await page.keyboard.press("Escape");
  await page.waitForFunction(() => !document.querySelector('[data-testid="lcd"]').textContent.includes("A:>"));

  const command = keys.getByRole("button", { name: "Ctrl+Enter Command" });
  await lcd.tap();
  await tap("Control");
  await keys.getByRole("button", { name: "F5 Copy", exact: true }).tap();
  await waitForLcd("to   STARTUP.CMD_");
  await tap("Escape");
  await lcd.filter({ hasText: "STARTUP.CMD", hasNotText: /Cancelled|Enter OK/ }).waitFor();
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

test("desktop name fields, Ctrl+R, single-file replacement and F7 from WORK to BASIC and back", { timeout: 90_000 }, async (t) => {
  const image = await commanderCard();
  disk(image, "WORK").write("NOTE.TXT", Buffer.from("FIRST LINE\r\n\x1a"));
  disk(image, "STORE").write("NOTE.TXT", Buffer.from("OTHER\r\n\x1a"));
  const server = await serve();
  const { chromium } = fromTecos("playwright");
  const browser = await chromium.launch();
  t.after(async () => { await browser.close(); server.close(); });
  const { page, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "lcd", 40);
  const lcd = page.getByTestId("lcd");
  const shown = text => lcd.filter({ hasText: text }).waitFor();
  await shown("A:WORK>");
  await lcd.click();
  await page.keyboard.type("cmdr\n");
  await shown("NOTE.TXT");
  // F4 edits an existing file in TED: find, replace, save and return.
  await page.keyboard.press("F4");
  await shown("F1 Help");
  await shown("FIRST LINE");
  await page.keyboard.press("Control+r");
  await shown("No search");
  await page.keyboard.press("Control+f");
  await shown("Find:");
  await page.keyboard.type("absent\n");
  await shown("Not found");
  await page.keyboard.press("Control+f");
  await shown("Find:");
  // Find keeps the last search, to edit.
  for (const _ of "absent") await page.keyboard.press("Backspace");
  await page.keyboard.type("LINE\n");
  await shown(/TXT +Found/);
  await page.keyboard.press("Control+r");
  await shown("Replace:");
  await page.keyboard.type("TEXT\n");
  await shown("FIRST TEXT");
  await page.keyboard.press("Control+s");
  await shown("Saved");
  await page.keyboard.press("Control+q");
  await shown(/\uFFFCNOTE\.TXT +128/); // the cursor is on it
  await page.keyboard.press("F5");
  await shown("Replace NOTE.TXT");
  await shown("Enter yes  Esc no");
  assert.doesNotMatch(await lcd.textContent(), /N skip|A all/);
  await page.keyboard.type("na");
  await page.keyboard.press("Escape");
  await shown("Cancelled");
  await page.keyboard.press("Control+F4");
  await shown("name NOTE.TXT_");
  await page.keyboard.press("Enter");
  await shown("F1 Help");
  await shown("FIRST TEXT");
  await page.keyboard.press("Control+q");
  await shown(/\uFFFCNOTE\.TXT +128/); // the cursor is on it
  // A new name opens Commander's own editor, with its own Ctrl+R.
  await page.keyboard.press("Shift+F4");
  await shown("name _");
  await page.keyboard.type("draft.txt\n");
  await shown("Esc Back");
  await page.keyboard.press("Control+r");
  await shown("Find");
  await page.keyboard.type("absent\n");
  await shown("No match");
  await page.keyboard.press("Escape");
  await shown("Cancelled");
  await page.keyboard.press("Shift+F4");
  await shown("name _");
  await page.keyboard.press("Escape");
  await lcd.filter({ hasText: "NOTE.TXT", hasNotText: /Cancelled|Enter OK/ }).waitFor();
  await page.getByText("Commander keys", { exact: true }).click();
  await page.getByRole("button", { name: "Ctrl+F4 Edit by name", exact: true }).click();
  await shown("name NOTE.TXT_");
  await page.keyboard.press("Escape");
  await lcd.filter({ hasText: "NOTE.TXT", hasNotText: /Cancelled|Enter OK/ }).waitFor();
  await lcd.click();
  await page.keyboard.press("F7");
  await shown("C:SYSTEM");
  for (let i = 0; i < 4; ++i) await page.keyboard.press("ArrowDown");
  await shown("BASIC");
  await page.keyboard.press("Enter");
  await shown("A:BASIC");
  await shown("B:STORE");
  await page.keyboard.press("F7");
  await page.keyboard.press("Control+ArrowLeft");
  await page.keyboard.press("Enter");
  await shown("A:WORK");
  await shown("NOTE.TXT");
  await page.keyboard.press("F3");
  await shown("FIRST TEXT");
  assert.deepEqual(errors, []);
});
