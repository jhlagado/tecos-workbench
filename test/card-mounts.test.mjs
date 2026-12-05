// The drives follow the running machine, not only the card's mounts. In
// Chromium, on the starter card, CD C:GAMES puts GAMES on the spare C:, and
// the Emulator page's drives line and the Card page's volumes show C: GAMES,
// with its files; Power cycle gives the card's own drives again, with GAMES
// on none. A reset keeps the drives CD set. Run npm run tecos first.

import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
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
  return open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "tms", "40");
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

test("a reset with GAMES on A keeps GAMES and its own startup, and CD A:SYSTEM brings SYSTEM back", { timeout: 180_000 }, async (t) => {
  const { context, page, errors, id } = await start(t);
  // The VDP's console is VDP.SVC, so a reset's banner and startup lines go to
  // the serial terminal until the last line, VDP.SVC, takes the console.
  // After a reset, the startup is done when that line has been echoed there
  // and the bare prompt is alone on the screen VDP.SVC cleared: until it is
  // in, the screen is the one from before the reset. The CCP prints a bare
  // prompt before each startup line's echo too, and a key typed then is lost
  // to the warm boot that ends the service's load.
  const startupDone = (name) =>
    page.waitForFunction(
      (n) => {
        const text = document.querySelector("[data-testid=serial]").textContent;
        const lines = globalThis.tecos.screen().filter((l) => l.trim() !== "");
        return text.slice(text.lastIndexOf("[reset]")).includes(`A:${n}>VDP.SVC`) && lines.length === 1 && new RegExp(`^A:${n}>\\s*$`).test(lines[0]);
      },
      name,
      { timeout: 60_000 },
    );
  await prompt(page);
  await type(page, "cd a:games\n");
  await prompt(page, "GAMES");
  await waitForDrives(page, /A: GAMES/);

  await page.getByRole("button", { name: "Reset", exact: true }).click();
  // The boot banner names A:'s volume, A: GAMES, which no command before the reset prints.
  await page.waitForFunction(
    () => {
      const text = document.querySelector("[data-testid=serial]").textContent;
      return /^A: GAMES\s*$/m.test(text.slice(text.lastIndexOf("[reset]")));
    },
    null,
    { timeout: 60_000 },
  );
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
