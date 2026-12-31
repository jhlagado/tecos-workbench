// Boot a ROM with a distinctive banner, through both ROM controls.
import { test } from "node:test";
import assert from "node:assert/strict";
import { disk } from "./lib/commander.mjs";
import { card, recipe, rom } from "./lib/page.mjs";
import { fromTecos } from "./lib/root.mjs";
import { open, serve } from "./lib/serve.mjs";
import { prompt, storedImage, type } from "./lib/workbench.mjs";

test("a local ROM boots a copy, survives power cycle and can be replaced by the supplied ROM", { timeout: 150_000 }, async (t) => {
  // Only the mounted volumes and the ROM sources need copying on every boot.
  const r = recipe();
  r.volumes = r.volumes.filter(v => v.mount || v.label === "TECOS-SRC");
  for (const c of r.components) c.files = c.files.filter(f => r.volumes.some(v => v.label === f.drive));
  const image = await card(r);
  const { rom: supplied, symbols } = rom();
  const changed = Buffer.from(supplied);
  const banner = symbols.get("BANNER");
  const puts = symbols.get("PUTS");
  const offset = banner - 0xc000 + 2; // Skip the leading CR LF.
  assert.equal(changed.toString("ascii", offset, offset + 5), "Tecos");
  const suffix = changed.toString("ascii", offset + 5, changed.indexOf(13, offset));
  changed.write("TECOS", offset);
  disk(image, "TECOS-SRC").write("TECOS.ROM", changed);
  // The shell clears the boot screen. Print the running ROM's banner again
  // through its own PUTS routine (ld hl,BANNER then jp PUTS).
  disk(image, "WORK").write("BANNER.COM", Buffer.from([0x21, banner, banner >> 8, 0xc3, puts, puts >> 8]));
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const { page, id, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "vdp", "40");
  const click = name => page.getByRole("button", { name, exact: true }).click();
  const show = async word => {
    await prompt(page);
    await type(page, "con tty\n");
    const serial = page.getByTestId("serial");
    await page.waitForFunction(() => document.querySelector("[data-testid=serial]").textContent.trimEnd().endsWith("A:WORK>"));
    await serial.click();
    await page.keyboard.type("banner\n", { delay: 30 });
    await page.waitForFunction(expected => {
      const output = document.querySelector("[data-testid=serial]").textContent;
      return output.trimEnd().replace(/\s+/g, " ").endsWith(expected);
    }, word + suffix + " A:WORK>");
  };
  await prompt(page);
  await page.waitForFunction(() => document.querySelector("[data-testid=saving]").textContent === "Saved");
  const before = await storedImage(page, id);
  await click("Load ROM…");
  const pick = buffer => page.locator('input[type=file][accept=".bin,.rom"]').setInputFiles({ name: "local.bin", mimeType: "application/octet-stream", buffer });
  await pick(Buffer.alloc(16));
  await page.getByRole("alert").filter({ hasText: "16,384" }).waitFor();
  await pick(Buffer.alloc(16384));
  await page.getByRole("alert").filter({ hasText: "signature" }).waitFor();
  await click("Boot TECOS.ROM from card");
  await page.getByRole("button", { name: "ROM: TECOS.ROM" }).waitFor();
  assert.equal(await page.getByLabel("Change card").innerText(), "Planted card copy");
  await show("TECOS");
  await click("Power cycle");
  await show("TECOS");
  await click("ROM: TECOS.ROM");
  await click("Restart this card with the supplied ROM");
  await show("Tecos");
  await click("Load ROM…");
  // Move the serial wait loop, including its relative branches and
  // absolute CALL, into the test ROM's missing-volume message. This
  // card has a mounted volume. Keep the shortened message terminated.
  // A queue tied to the published CINRX address would stall here.
  const loop = symbols.get("CINLP") - 0xc000;
  const end = symbols.get("CINRX") - 0xc000 + 5;
  assert.equal(changed[end - 1], 0xc9);
  const message = Buffer.from("No volume mounted, error ");
  const start = changed.indexOf(message);
  assert.ok(start >= 0 && end > loop && end - loop < message.length);
  const scratch = start + message.length - (end - loop);
  changed[scratch - 1] = 0;
  const target = 0xc000 + scratch;
  changed.copy(changed, scratch, loop, end);
  changed.set([0xc3, target & 255, target >> 8], loop);
  await pick(changed);
  await page.getByRole("button", { name: "ROM: local.bin" }).waitFor();
  await show("TECOS");
  assert.deepEqual(await storedImage(page, id), before);
  await page.reload();
  await page.getByRole("button", { name: "Load ROM…" }).waitFor();
  await show("Tecos");
  assert.deepEqual(errors, []);
});
