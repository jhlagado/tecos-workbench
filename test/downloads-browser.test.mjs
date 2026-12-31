import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { recipe, web } from "./lib/assets.mjs";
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
  await page.getByRole("heading", { name: `Current release · Starter ${recipe().revision}` }).waitFor();
  assert.equal(server.asked.some((path) => path.startsWith("/starter/files/")), false);
  const download = async (role, name, filename) => {
    const control = page.getByRole(role, { name, exact: true });
    const [file] = await Promise.all([page.waitForEvent("download", { timeout: 100_000 }), control.click()]);
    assert.equal(file.suggestedFilename(), filename);
    return readFileSync(await file.path());
  };
  const rom = readFileSync(resolve(ROOT, "tec-os/dist/tecos.rom"));
  assert.deepEqual(await download("link", "Download Tecos ROM (.bin)", "tecos.bin"), rom);
  assert.deepEqual(decodeHex(await download("link", "Download Tecos ROM (Intel HEX)", "tecos.hex")), rom);
  const image = await download("button", "Download starter image (.img)", "starter.img");
  assert.ok(image.equals(readFileSync(resolve(ROOT, "tec-os/dist/starter.img"))));
  assert.equal(page.url(), url);
  await page.reload();
  await empty.waitFor();
});

test("release checks recover on focus and refresh waits for downloads and power off", async (t) => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage();
  page.setDefaultTimeout(15_000);
  const focus = () => page.evaluate(() => window.dispatchEvent(new Event("focus")));
  const refresh = page.getByRole("button", { name: "Refresh Workbench" });
  const build = JSON.parse(readFileSync(resolve(ROOT, "app/dist/build.json"), "utf8"));
  let online = false;
  let release;
  const pending = new Promise((done) => release = done);
  await page.route("**/starter/recipe.json", async (route) => {
    await pending;
    return online ? route.continue() : route.abort();
  });
  await page.route("**/build.json", (route) => online ? route.fulfill({ json: build }) : route.abort());
  await page.goto(`http://127.0.0.1:${server.address().port}/#/`);
  await page.getByText("Checking starter release…").waitFor();
  release();
  await page.getByText("Starter release unavailable").waitFor();
  assert.equal(await refresh.count(), 0);
  online = true;
  await focus();
  await page.getByText(`Current release · Starter ${recipe().revision}`).waitFor();
  assert.equal(await refresh.count(), 0);
  build.workbench.commit = "a".repeat(40);
  await focus();
  await refresh.waitFor();
  const blocked = page.getByText("Finish the current operation and power off before refreshing.");
  for (const role of ["button", "menuitem"]) {
    const request = page.waitForRequest("**/starter/recipe.json");
    let finish;
    const delay = new Promise((done) => finish = done);
    await page.route("**/starter/recipe.json", async (route) => {
      await delay;
      await route.abort();
    }, { times: 1 });
    if (role === "menuitem") await page.getByRole("menuitem", { name: "Card", exact: true }).click();
    await page.getByRole(role, { name: "Download starter image (.img)" }).click();
    await request;
    await refresh.click();
    await blocked.waitFor();
    finish();
    await blocked.waitFor({ state: "hidden" });
  }
  const dialog = page.waitForEvent("dialog");
  const click = refresh.click();
  await (await dialog).dismiss();
  await click;
  await refresh.waitFor();
  await page.getByRole("button", { name: "Create starter card" }).click();
  await page.getByText(`Emulator: Starter ${recipe().revision}, running`).waitFor({ timeout: 60_000 });
  await page.getByText(/Save your work and power off the emulator/).waitFor();
  assert.equal(await refresh.count(), 0);
});
