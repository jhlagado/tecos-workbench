// The drives follow the running machine, not only the card's mounts. In
// Chromium, on the starter card, CD C:GAMES puts GAMES on the spare C:, and
// the Emulator page's drives line and the Card page's volumes show C: GAMES,
// with its files; Power cycle gives the card's own drives again, with GAMES
// on none. A reset keeps the drives CD set. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { untilLcd } from "./lib/lcd.mjs";
import { open, serve } from "./lib/serve.mjs";
import { cardPage, chooseVolume, drives, emulatorPage, fileRow, prompt, serial, type, volumes, waitForDrives } from "./lib/workbench.mjs";

const OWN = ["A: SYSTEM", "B: WORK", "ASM", "BASIC", "MON3", "GAMES"];

async function start(t) {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  return open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "vdp", "40");
}

test("CD C:GAMES shows C: GAMES in the drives line and the volumes, and Power cycle gives the card's own drives again", { timeout: 180_000 }, async (t) => {
  const { context, page, errors, id } = await start(t);
  await prompt(page);
  assert.equal(await drives(page), "A: SYSTEM   B: WORK", "the card's own drives");
  await cardPage(page, id);
  assert.deepEqual(await volumes(page), OWN);

  await emulatorPage(page);
  await type(page, "cd c:games\n");
  await waitForDrives(page, /C: GAMES/);
  assert.equal(await drives(page), "A: SYSTEM   B: WORK   C: GAMES", "GAMES on C:");
  await cardPage(page, id);
  assert.deepEqual(await volumes(page), ["A: SYSTEM", "B: WORK", "ASM", "BASIC", "MON3", "C: GAMES"]);
  await chooseVolume(page, "GAMES");
  await fileRow(page, "CAVERNS.COM").waitFor({ timeout: 60_000 });
  await chooseVolume(page, "SYSTEM");
  await fileRow(page, "SAMPLE.ASM").waitFor({ timeout: 60_000 });
  assert.equal(await fileRow(page, "CAVERNS.COM").count(), 0, "A:'s files listed");

  await emulatorPage(page);
  await page.getByTestId("pause").click();
  assert.equal(await page.getByTestId("pause").textContent(), "Run");
  await page.getByRole("button", { name: "Power cycle", exact: true }).click();
  await page.waitForFunction(() => document.querySelector("[data-testid=drives]")?.textContent === "A: SYSTEM   B: WORK", null, { timeout: 60_000 });
  await cardPage(page, id);
  assert.deepEqual(await volumes(page), OWN, "the card's own drives while paused");
  await chooseVolume(page, "GAMES");
  await fileRow(page, "CAVERNS.COM").waitFor({ timeout: 10_000 }); // GAMES's files, though it is on no drive
  await emulatorPage(page);
  await page.getByTestId("pause").click();
  await prompt(page);
  assert.equal(await drives(page), "A: SYSTEM   B: WORK", "the card's own drives after Power cycle");
  assert.deepEqual(errors, []);
  await context.close();
});

test("a reset with GAMES on A keeps GAMES and its own startup, whose VDP.SVC takes the console, and CD A:SYSTEM brings SYSTEM back", { timeout: 180_000 }, async (t) => {
  const { context, page, errors, id } = await start(t);
  // The LCD is Tecos's own console. A reset runs GAMES's own startup, not
  // the one the page prepared on SYSTEM: SHELL.SVC, VDP.SVC and GLCD.SVC.
  // On a board with both displays VDP.SVC takes the console from the LCD,
  // GLCD.SVC then gives way, and the page shows the VDP in the main spot.
  // The startup is done when the bare prompt follows GLCD.SVC's echo there: a
  // key typed before it is lost to the warm boot that ends the service's load.
  const startupDone = async (name) => {
    await page.waitForFunction(
      (n) => {
        const lines = globalThis.tecos.screen().filter((l) => l.trim());
        return lines.at(-2)?.trimEnd() === `A:${n}>GLCD.SVC` && new RegExp(`^A:${n}>[ ?]*$`).test(lines.at(-1).trimEnd());
      },
      name,
      { timeout: 60_000 },
    );
    await page.waitForFunction(() => document.querySelector("[data-console]").dataset.console === "vdp", null, { timeout: 30_000 });
  };
  await prompt(page);
  await type(page, "cd a:games\n");
  await prompt(page, "GAMES");
  await waitForDrives(page, /A: GAMES/);

  await page.getByRole("button", { name: "Reset", exact: true }).click();
  // The boot banner names A:'s volume, A: GAMES, which no command before the reset prints.
  await untilLcd(page, (lines) => lines.includes("A: GAMES"), "the banner's A: GAMES");
  await startupDone("GAMES");
  assert.ok((await serial(page)).includes("[reset]"));
  assert.match(await drives(page), /A: GAMES/, "a reset keeps the changed drive");
  await type(page, "cd a:system\n");
  await prompt(page);
  await waitForDrives(page, /A: SYSTEM/);
  await cardPage(page, id);
  assert.equal((await volumes(page))[0], "A: SYSTEM");
  await chooseVolume(page, "SYSTEM");
  await fileRow(page, "SAMPLE.ASM").waitFor({ timeout: 60_000 });
  assert.equal(await fileRow(page, "CAVERNS.COM").count(), 0, "SYSTEM's files, not GAMES's");
  assert.deepEqual(errors, []);
  await context.close();
});
