// Boot the first edit described on TECOS-SRC, through both ROM controls.
import { test } from "node:test";
import assert from "node:assert/strict";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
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
  const volume = findVolume(parseContainer(image), "TECOS-SRC");
  const { rom: supplied, symbols } = rom();
  const changed = Buffer.from(supplied);
  const offset = changed.indexOf("[Press a key]$");
  assert.ok(offset > 0);
  changed.write("[PRESS A KEY]", offset);
  new CpmVolume(volumePayload(image, volume), volume.g).write("TECOS.ROM", changed);
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const { page, id, errors } = await open(browser, `http://127.0.0.1:${server.address().port}/`, image, "vdp", "40");
  const click = name => page.getByRole("button", { name, exact: true }).click();
  const show = async word => {
    await prompt(page);
    // The screens invert a cell. Only the serial console prints MoreMsg.
    await type(page, "con tty\n");
    const serial = page.getByTestId("serial");
    await page.waitForFunction(() => document.querySelector("[data-testid=serial]").textContent.trimEnd().endsWith("A:WORK>"));
    await serial.click();
    await page.keyboard.type("type c:help.txt\n", { delay: 30 });
    await page.waitForFunction(text => document.querySelector("[data-testid=serial]").textContent.endsWith(text), word);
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
  await show("[PRESS A KEY]");
  await click("Power cycle");
  await show("[PRESS A KEY]");
  await click("ROM: TECOS.ROM");
  await click("Restart this card with the supplied ROM");
  await show("[Press a key]");
  await click("Load ROM…");
  // Move the serial wait loop, including its relative branches and
  // absolute CALL, to the free ROM tail. CINRX is no longer at its
  // published address, so a PC-based input queue would stall.
  const loop = symbols.get("CINLP") - 0xc000;
  const end = symbols.get("CINRX") - 0xc000 + 5;
  assert.equal(changed[end - 1], 0xc9);
  changed.copy(changed, 0x3f00, loop, end);
  changed.set([0xc3, 0, 0xff], loop);
  await pick(changed);
  await page.getByRole("button", { name: "ROM: local.bin" }).waitFor();
  await show("[PRESS A KEY]");
  assert.deepEqual(await storedImage(page, id), before);
  await page.reload();
  await page.getByRole("button", { name: "Load ROM…" }).waitFor();
  await show("[Press a key]");
  assert.deepEqual(errors, []);
});
