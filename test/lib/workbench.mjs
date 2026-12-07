// The Workbench's pages as the browser tests use them: the Emulator page's
// screens and drives, the Card page's volumes and files, and the cards the
// library holds. Each takes a Playwright page that open() in serve.mjs gave.

import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { ALL_OPEN, LIBRARY } from "./serve.mjs";

const byTest = (page, id) => page.locator(`[data-testid=${id}]`);

/** Wait for the bare prompt of volume NAME on A: on the screen Tecos shows. */
export const prompt = (page, name = "SYSTEM", timeout = 60_000) =>
  page.waitForFunction((n) => globalThis.tecos?.screen().some((l) => new RegExp(`^A:${n}>\\s*$`).test(l)), name, { timeout });

/**
 * Start the Emulator page on the VDP, whose text globalThis.tecos.screen()
 * reads, unless a display was chosen: a first visit starts on the LCD. Every
 * pane starts open unless the page has saved its own.
 */
export const startOnVdp = (page) =>
  page.addInitScript(([name, panes]) => {
    if (!localStorage.getItem(`${name}.display`)) localStorage.setItem(`${name}.display`, "vdp");
    if (!localStorage.getItem(`${name}.panes`)) localStorage.setItem(`${name}.panes`, JSON.stringify(panes));
  }, [LIBRARY, ALL_OPEN]);

/** The screen's lines, as globalThis.tecos.screen() reads them. */
export const screen = (page) => page.evaluate(() => globalThis.tecos.screen().map((l) => l.trimEnd()));

/** Move to ROUTE in the same document, as a link does: the machine keeps running. */
export async function go(page, route) {
  await page.evaluate((r) => {
    location.hash = r;
  }, route);
}

export const emulatorPage = async (page) => {
  await go(page, "#/emulator");
  await byTest(page, "vdp").waitFor();
};

export async function cardPage(page, id) {
  await go(page, `#/cards/${id}`);
  await page.getByRole("region", { name: "Volumes" }).waitFor();
}

/** The Emulator page's drives, as the Files link's title gives them: "A: SYSTEM  B: WORK". */
export const drives = (page) => byTest(page, "drives").getAttribute("title");
export const waitForDrives = (page, pattern, timeout = 60_000) =>
  page.waitForFunction((source) => new RegExp(source).test(document.querySelector("[data-testid=drives]")?.title ?? ""), pattern.source, { timeout });

/** The serial terminal's text. */
export const serial = (page) => byTest(page, "serial").textContent();

/** Give the machine the keys, by clicking its screen, and type TEXT on it. */
export async function type(page, text, delay = 20) {
  await byTest(page, "vdp").click();
  await page.keyboard.type(text, { delay });
}

/** The Card page's volumes: "A: SYSTEM", "ASM" and so on, a letter for each volume on a drive. */
export const volumes = (page) => page.getByRole("region", { name: "Volumes" }).locator("button .font-medium").allTextContents();
export const volumeButton = (page, label) =>
  page.getByRole("region", { name: "Volumes" }).locator("button").filter({ has: page.locator(".font-medium", { hasText: new RegExp(`(^|: )${label}$`) }) });
export const chooseVolume = (page, label) => volumeButton(page, label).click();

/** The Card page's file rows. */
export const fileRows = (page) => page.getByRole("region", { name: "Files" }).locator("tbody tr");
export const fileRow = (page, name) => fileRows(page).filter({ has: page.locator("td.font-mono", { hasText: new RegExp(`^${name.replace(".", "\\.")}$`) }) });
export const fileNames = (page) => page.getByRole("region", { name: "Files" }).locator("tbody tr td.font-mono").allTextContents();

/** Download NAME from the Card page; give its bytes, or null if nothing came. */
export async function downloadFile(page, name) {
  const row = fileRow(page, name);
  await row.waitFor({ timeout: 60_000 });
  await page.getByRole("button", { name: `Commands for ${name}`, exact: true }).click();
  const [d] = await Promise.all([page.waitForEvent("download"), page.getByRole("menuitem", { name: "Download", exact: true }).click()]);
  assert.equal(d.suggestedFilename(), name);
  return readFileSync(await d.path());
}

/** Choose FILES, as { name, text }, in the Card page's Upload. */
export async function upload(page, files) {
  await page.getByTestId("upload-chooser").setInputFiles(files.map(({ name, text, mimeType = "application/octet-stream" }) => ({ name, mimeType, buffer: Buffer.from(text) })));
}

/** A toast with TEXT, as the application shows success and failure. */
export const toast = (page, text, timeout = 30_000) => page.locator("[data-sonner-toast]").filter({ hasText: text }).first().waitFor({ timeout });

/** The card's record in the library. */
export const cardRecord = (page, id) =>
  page.evaluate(
    ([name, id]) =>
      new Promise((ok, no) => {
        const r = indexedDB.open(name);
        r.onerror = () => no(r.error);
        r.onsuccess = () => {
          const get = r.result.transaction("cards").objectStore("cards").get(id);
          get.onerror = () => no(get.error);
          get.onsuccess = () => (r.result.close(), ok(get.result));
        };
      }),
    [LIBRARY, id],
  );

/**
 * The card's newest image in the library, read from IndexedDB and handed over
 * as a download, so every byte comes across; checked against its SHA-256 there.
 */
export async function storedImage(page, id) {
  const [download, snapshot] = await Promise.all([
    page.waitForEvent("download"),
    page.evaluate(
      ([name, id]) =>
        new Promise((ok, no) => {
          const r = indexedDB.open(name);
          r.onerror = () => no(r.error);
          r.onsuccess = () => {
            const db = r.result;
            const tx = db.transaction(["cards", "versions"]);
            const card = tx.objectStore("cards").get(id);
            card.onsuccess = () => {
              const get = tx.objectStore("versions").get([id, card.result.version]);
              get.onerror = () => (db.close(), no(get.error));
              get.onsuccess = async () => {
                db.close();
                try {
                  const bytes = new Uint8Array(get.result.image);
                  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
                  const sha256 = Array.from(digest, (b) => b.toString(16).padStart(2, "0")).join("");
                  const url = URL.createObjectURL(new Blob([bytes]));
                  const link = Object.assign(document.createElement("a"), { href: url, download: "stored-card.img" });
                  link.click();
                  ok({ url, bytes: bytes.length, sha256, version: card.result.version });
                } catch (error) {
                  no(error);
                }
              };
            };
            card.onerror = () => (db.close(), no(card.error));
          };
        }),
      [LIBRARY, id],
    ),
  ]);
  try {
    const bytes = new Uint8Array(readFileSync(await download.path()));
    assert.equal(bytes.length, snapshot.bytes, "every byte of the stored card");
    assert.equal(createHash("sha256").update(bytes).digest("hex"), snapshot.sha256, "the download matches IndexedDB");
    return bytes;
  } finally {
    await page.evaluate((url) => URL.revokeObjectURL(url), snapshot.url);
  }
}
