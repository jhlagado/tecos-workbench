// CD changes the running mounts. Reset keeps them and power cycle restores them.
import { test } from "node:test";
import assert from "node:assert/strict";
import { card, web } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { untilLcd } from "./lib/lcd.mjs";
import { open, serve } from "./lib/serve.mjs";
import { cardPage, chooseVolume, drives, emulatorPage, fileRow, prompt, serial, type, volumes, waitForDrives } from "./lib/workbench.mjs";

const SOURCE = ["CMDR-SRC", "TED-SRC", "TAS-SRC", "BASIC-SRC", "UTIL-SRC", "LIVE-SRC", "TECOS-SRC"];
const OWN = ["A: WORK", "B: STORE", "C: SYSTEM", "ASM", "BASIC", ...SOURCE];

async function start(t) {
  web();
  const { chromium } = fromTecos("playwright");
  const server = await serve();
  t.after(() => server.close());
  const browser = await chromium.launch();
  t.after(() => browser.close());
  return open(browser, `http://127.0.0.1:${server.address().port}/`, await card(), "vdp", "40");
}

test("CD B:BASIC shows B: BASIC in the drives line and the volumes, and Power cycle gives the card's own drives again", { timeout: 180_000 }, async (t) => {
  const { context, page, errors, id } = await start(t);
  await prompt(page);
  assert.equal(await drives(page), "A: WORK  B: STORE  C: SYSTEM", "the card's own drives");
  await cardPage(page, id);
  assert.deepEqual(await volumes(page), OWN);

  await emulatorPage(page);
  await type(page, "cd b:basic\n");
  await waitForDrives(page, /B: BASIC/);
  assert.equal(await drives(page), "A: WORK  B: BASIC  C: SYSTEM", "BASIC on B:");
  await cardPage(page, id);
  assert.deepEqual(await volumes(page), ["A: WORK", "STORE", "C: SYSTEM", "ASM", "B: BASIC", ...SOURCE]);
  await chooseVolume(page, "BASIC");
  await fileRow(page, "CAVERNS.BAS").waitFor({ timeout: 60_000 });
  await chooseVolume(page, "SYSTEM");
  await fileRow(page, "SHELL.COM").waitFor({ timeout: 60_000 });
  assert.equal(await fileRow(page, "CAVERNS.BAS").count(), 0, "SYSTEM's files listed");

  await emulatorPage(page);
  await page.getByTestId("pause").click();
  assert.equal(await page.getByTestId("pause").textContent(), "Run");
  await page.getByRole("button", { name: "Power cycle", exact: true }).click();
  await page.waitForFunction(() => document.querySelector("[data-testid=drives]")?.title === "A: WORK  B: STORE  C: SYSTEM", null, { timeout: 60_000 });
  await cardPage(page, id);
  assert.deepEqual(await volumes(page), OWN, "the card's own drives while paused");
  await chooseVolume(page, "BASIC");
  await fileRow(page, "CAVERNS.BAS").waitFor({ timeout: 10_000 }); // BASIC's files, though it is on no drive
  await emulatorPage(page);
  await page.getByTestId("pause").click();
  await prompt(page);
  assert.equal(await drives(page), "A: WORK  B: STORE  C: SYSTEM", "the card's own drives after Power cycle");
  assert.deepEqual(errors, []);
  await context.close();
});

test("reset keeps BASIC on A and starts the shell from C:SYSTEM", { timeout: 180_000 }, async (t) => {
  const { context, page, errors, id } = await start(t);
  const startupDone = async (name) => {
    await page.waitForFunction(
      (n) => {
        const lines = globalThis.tecos.screen().filter((l) => l.trim());
        return lines.at(-4)?.trimEnd() === "Tecos 0.1 HELP CMDR" &&
          lines.at(-3)?.trimEnd() === "B:STORE C:SYSTEM" &&
          /^\d+ bytes free  CD$/.test(lines.at(-2)?.trimEnd()) &&
          new RegExp(`^A:${n}>[ ?]*$`).test(lines.at(-1).trimEnd());
      },
      name,
      { timeout: 60_000 },
    );
    await page.waitForFunction(() => document.querySelector("[data-console]").dataset.console === "vdp", null, { timeout: 30_000 });
  };
  await prompt(page);
  await type(page, "cd a:basic\n");
  await prompt(page, "BASIC");
  await waitForDrives(page, /A: BASIC/);

  await page.getByRole("button", { name: "Reset", exact: true }).click();
  // The boot banner names A:'s volume, A: BASIC, which no command before the reset prints.
  await untilLcd(page, (lines) => lines.includes("A: BASIC"), "the banner's A: BASIC");
  await startupDone("BASIC");
  assert.ok((await serial(page)).includes("[reset]"));
  assert.match(await drives(page), /A: BASIC/, "a reset keeps the changed drive");
  await type(page, "cd a:work\n");
  await prompt(page);
  await waitForDrives(page, /A: WORK/);
  await cardPage(page, id);
  assert.equal((await volumes(page))[0], "A: WORK");
  await chooseVolume(page, "SYSTEM");
  await fileRow(page, "SHELL.COM").waitFor({ timeout: 60_000 });
  assert.equal(await fileRow(page, "CAVERNS.BAS").count(), 0, "SYSTEM's files, not BASIC's");
  assert.deepEqual(errors, []);
  await context.close();
});
