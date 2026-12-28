import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { web } from "./lib/assets.mjs";
import { ROOT, fromTecos } from "./lib/root.mjs";
import { serve } from "./lib/serve.mjs";

function decodeHex(bytes) {
  const lines = bytes.toString("ascii").trimEnd().split(/\r?\n/);
  assert.equal(lines.pop(), ":00000001FF");
  const image = [];
  for (const line of lines) {
    assert.match(line, /^:(?:[0-9A-F]{2})+$/);
    const record = Buffer.from(line.slice(1), "hex");
    assert.equal(record.length, record[0] + 5);
    assert.equal(record.readUInt16BE(1), image.length);
    assert.equal(record[3], 0);
    assert.equal(record.reduce((sum, byte) => sum + byte, 0) & 255, 0);
    image.push(...record.subarray(4, -1));
  }
  return Buffer.from(image);
}

test("Cards downloads the supplied ROM in both formats and the starter image without creating a card", async (t) => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  const url = `http://127.0.0.1:${server.address().port}/#/`;
  await page.goto(url);
  const empty = page.getByText("No cards yet.", { exact: false });
  await empty.waitFor();
  assert.equal(server.asked.includes("/starter/recipe.json"), false);
  const download = async (role, name, filename) => {
    const control = page.getByRole(role, { name, exact: true });
    const [file] = await Promise.all([page.waitForEvent("download", { timeout: 100_000 }), control.click()]);
    assert.equal(file.suggestedFilename(), filename);
    return readFileSync(await file.path());
  };
  const rom = readFileSync(resolve(ROOT, "tec-os/dist/tecos.rom"));
  assert.deepEqual(await download("link", "Tecos ROM (.bin)", "tecos.bin"), rom);
  assert.deepEqual(decodeHex(await download("link", "Tecos ROM (Intel HEX)", "tecos.hex")), rom);
  const image = await download("button", "Starter card (.img)", "starter.img");
  assert.ok(image.equals(readFileSync(resolve(ROOT, "tec-os/dist/starter.img"))));
  assert.equal(page.url(), url);
  await page.reload();
  await empty.waitFor();
});
