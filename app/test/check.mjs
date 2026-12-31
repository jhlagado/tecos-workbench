// Drive the built application in Chromium, by mouse and by keyboard: the
// shell and its hash routes; shadcn/ui's menu bar, dialog, drop-down menu and
// data table under Preact (WB-2, WB-19); and the card library: the starter
// card on a first visit, new, import, export, duplicate, rename and delete,
// and a card's volumes and files, with the versions each card keeps. Run
// `npm run build` first. Each run starts with an empty browser profile. Prints
// one line per check and exits non-zero if any fails. Set CHECK_SCREENSHOT to
// a file name to keep a picture of the Cards page, and CHECK_BAIL to stop at
// the first failure, as the checks after it start from where it left the page.
import { spawn } from "node:child_process";
import { copyFileSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";
import { createRequire } from "node:module";
import { LEAN_CHROMIUM } from "../../test/lib/root.mjs";
import { isPrompt, untilLcd } from "../../test/lib/lcd.mjs";
import { untilGlcd } from "../../test/lib/glcd.mjs";
import { findVolume, parseContainer, volumePayload } from "../../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../../tec-os/tools/lib/cpmfs.mjs";

// Playwright comes from the machine (NODE_PATH), not from this package.
const { chromium } = createRequire(import.meta.url)("playwright");

const port = 4173;
const base = `http://127.0.0.1:${port}/`;
const root = new URL("..", import.meta.url).pathname;
const starter = `Starter ${JSON.parse(readFileSync(join(root, "dist/starter/recipe.json"), "utf8")).revision}`;
try {
  await fetch(base);
  console.error(`port ${port} is already serving something; stop it first`);
  process.exit(2);
} catch {
  // Free, as it should be.
}
const server = spawn(process.execPath, [`${root}node_modules/vite/bin/vite.js`, "preview", "--host", "127.0.0.1", "--port", String(port), "--strictPort"], {
  cwd: root,
  stdio: "ignore",
});

const results = [];
const record = (ok, name) => {
  results.push([ok, name]);
  console.log(`${ok ? "pass" : "FAIL"}  ${name}`);
};
// A promise that fails after its check has finished is a failure too, not a crash.
process.on("unhandledRejection", (error) => record(false, `unhandled: ${String(error?.message ?? error).split("\n")[0]}`));
const check = async (name, fn) => {
  try {
    await fn();
    record(true, name);
  } catch (error) {
    // Playwright's first line, and what it was waiting for, when it says.
    const waiting = error.message.match(/waiting for (.*)/)?.[1];
    record(false, `${name}: ${error.message.split("\n")[0]}${waiting ? ` (waiting for ${waiting})` : ""}`);
    if (process.env.CHECK_BAIL) throw new Error("stopped at the first failure (CHECK_BAIL)");
  }
};
const expect = (actual, wanted, what) => {
  if (actual !== wanted) throw new Error(`${what}: got ${JSON.stringify(actual)}, wanted ${JSON.stringify(wanted)}`);
};

let browser;
const scratch = mkdtempSync(join(tmpdir(), "workbench-check-"));
try {
  for (let i = 0; i < 50; i++) {
    try {
      await fetch(base);
      break;
    } catch {
      await sleep(100);
    }
  }
  // The strict tests' process layout, which keeps the page inside their memory guard.
  browser = await chromium.launch({ args: LEAN_CHROMIUM });
  const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));

  const role = (r, name) => page.getByRole(r, { name, exact: true });
  const heading = (name) => role("heading", name);
  const hash = () => page.evaluate(() => location.hash);
  const selection = () => page.getByTestId("selection").textContent();
  const names = () => page.locator("tbody tr td:nth-child(2)").allTextContents();
  const files = () => role("region", "Files").locator("tbody tr td:nth-child(2)").allTextContents();
  const toast = (text) => page.locator("[data-sonner-toast]").filter({ hasText: text }).first().waitFor();
  // The file a download gives, waited for together with ACTION, so a failed
  // action can't leave the wait to reject unheard.
  const download = async (action) => (await Promise.all([page.waitForEvent("download"), action()]))[0];
  const rowCommand = async (card, command) => {
    await role("button", `Commands for ${card}`).click();
    await role("menuitem", command).click();
  };
  const idOf = async (card) => (await role("link", card).first().getAttribute("href")).replace("#/cards/", "");
  // Files dropped on a region, as a drag from the desktop delivers them.
  const drop = (target, list) =>
    target.evaluate((el, list) => {
      const data = new DataTransfer();
      for (const { name, text } of list) data.items.add(new File([text], name));
      for (const type of ["dragover", "drop"]) el.dispatchEvent(new DragEvent(type, { bubbles: true, cancelable: true, dataTransfer: data }));
    }, list);
  // How many versions IndexedDB holds for a card.
  const versions = (id) =>
    page.evaluate(
      (id) =>
        new Promise((resolve, reject) => {
          const open = indexedDB.open("tecos-workbench");
          open.onerror = () => reject(open.error);
          open.onsuccess = () => {
            const count = open.result.transaction("versions").objectStore("versions").count(IDBKeyRange.bound([id, 0], [id, Infinity]));
            count.onsuccess = () => {
              resolve(count.result);
              open.result.close();
            };
          };
        }),
      id,
    );
  const screen = () => page.evaluate(() => globalThis.tecos.screen().join("\n"));
  // Wait for PATTERN on Tecos's screen, or fail with the screen's last lines.
  const onScreen = async (pattern, timeout = 30000) => {
    try {
      await page.waitForFunction((source) => new RegExp(source).test(globalThis.tecos.screen().join("\n")), pattern.source, { timeout });
    } catch {
      const tail = (await screen()).trimEnd().split("\n").slice(-4).map((line) => line.trimEnd()).join(" / ");
      throw new Error(`screen: wanted ${pattern}, it ends "${tail}"`);
    }
  };
  const emulatorCard = () => page.getByTestId("emulator-card").textContent();
  // Type a command at Tecos's prompt, a key at a time as the matrix takes them.
  const command = async (text) => {
    await page.keyboard.type(text, { delay: 30 });
    await page.keyboard.press("Enter");
  };
  const tecos = (name) => readFileSync(new URL(`../../tec-os/dist/files/${name}`, import.meta.url));
  const sidebar = page.locator("nav[aria-label=Pages]").first();
  const current = () => sidebar.locator("[aria-current=page]").allTextContents();
  const focusIs = async (pattern) => {
    try {
      await page.waitForFunction(
        (source) => new RegExp(source).test((document.activeElement?.textContent ?? "").trim()),
        pattern.source,
        { timeout: 2000 },
      );
    } catch {
      const at = await page.evaluate(() => (document.activeElement?.textContent ?? "").trim().slice(0, 40));
      throw new Error(`focus: wanted ${pattern}, focus is on "${at}"`);
    }
  };

  // The console's display, whether a pane is open, and Tecos's prompt on the LCD.
  const consoleOn = (target, display) =>
    target.waitForFunction((d) => document.querySelector("[data-console]").dataset.console === d, display, { timeout: 30000 });
  const paneOpen = (target, pane) => target.locator(`section[data-pane=${pane}] > button`).getAttribute("aria-expanded");
  const lcdPrompt = (target, timeout = 30000) => untilLcd(target, (lines) => isPrompt(lines.at(-1)), "Tecos's prompt", timeout);
  // A page of its own is a profile of its own: a first visit. These run before
  // the main page loads, so only one machine runs at a time.
  await check("a first visit starts on the LCD, with its pane open and the GLCD's and the VDP's folded", async () => {
    const fresh = await browser.newPage({ viewport: { width: 1280, height: 800 } });
    fresh.on("pageerror", (e) => errors.push(e.message));
    try {
      await fresh.goto(base);
      await fresh.getByRole("heading", { name: "Emulator", exact: true }).waitFor();
      await lcdPrompt(fresh, 60000);
      await consoleOn(fresh, "lcd");
      expect(await paneOpen(fresh, "vdp"), "false", "the VDP's pane");
      expect(await paneOpen(fresh, "glcd"), "false", "the GLCD's pane");
      expect(await paneOpen(fresh, "lcd"), "true", "the LCD's pane");
      expect(await fresh.getByTestId("vdp").isVisible(), false, "the VDP is folded away");
      expect(await fresh.getByTestId("lcd").isVisible(), true, "the LCD is shown");
      expect(await fresh.getByTestId("glcd").isVisible(), false, "the GLCD is folded away");
    } finally {
      await fresh.close();
    }
  });

  await check("on a phone a bottom bar navigates and the cards are a list", async () => {
    const phone = await browser.newPage({ viewport: { width: 390, height: 844 } });
    phone.on("pageerror", (e) => errors.push(e.message));
    try {
      await phone.goto(base);
      await phone.getByRole("heading", { name: "Emulator", exact: true }).waitFor();
      const navs = phone.locator("nav[aria-label=Pages]");
      expect(await navs.nth(0).isVisible(), false, "sidebar hidden");
      expect(await navs.nth(1).isVisible(), true, "bottom bar shown");
      await navs.nth(1).getByRole("link", { name: "Cards", exact: true }).click();
      await phone.getByRole("heading", { name: "Cards", exact: true }).waitFor();
      const list = phone.getByRole("list", { name: "Cards", exact: true });
      await list.getByRole("link", { name: /^Starter \d+/ }).waitFor({ timeout: 20000 });
      expect(await phone.locator("table").first().isVisible(), false, "table hidden");
      await navs.nth(1).getByRole("link", { name: "Emulator", exact: true }).click();
      await phone.getByRole("heading", { name: "Emulator", exact: true }).waitFor();
      expect(await phone.evaluate(() => location.hash), "#/emulator", "the bottom bar's Emulator");
    } finally {
      await phone.close();
    }
  });

  // These checks read the VDP's text, so choose it before the first visit.
  await page.addInitScript(() => {
    if (!localStorage.getItem("tecos-workbench.display")) localStorage.setItem("tecos-workbench.display", "vdp");
  });
  await page.goto(base);

  await check("a first visit makes the starter card and starts it on the Emulator page; the Cards page lists it", async () => {
    await page.waitForFunction((text) => document.querySelector("[data-testid=emulator-card]")?.textContent === text, `Emulator: ${starter}, running`, { timeout: 60000 });
    await heading("Emulator").waitFor();
    expect(await hash(), "#/emulator", "address");
    expect(await page.evaluate(() => "__k" in document.getElementById("app")), true, "Preact's root marker");
    await onScreen(/A:SYSTEM>\s*$/, 60000);
    await role("link", "Cards").first().click();
    await heading("Cards").waitFor();
    expect(await page.title(), "Cards · Tecos Workbench", "title");
    expect((await current()).join("|"), "Cards", "current page in the sidebar");
    expect((await names()).join("|"), starter, "the library");
    const source = page.locator("tbody tr td:nth-child(5)").first();
    await source.getByText("Latest").waitFor();
    expect(await source.textContent(), `Based on ${starter}Latest`, "came from");
    expect(errors.length, 0, `errors ${errors.join(" | ")}`);
  });

  await check("the status bar names the emulator's card and the storage state", async () => {
    expect(await page.getByTestId("emulator-card").textContent(), `Emulator: ${starter}, running`, "emulator");
    await page.waitForFunction(() => !document.querySelector("[data-testid=storage-state]").textContent.includes("unknown"));
    const storage = await page.getByTestId("storage-state").textContent();
    expect(/^Storage: (persistent|may be cleared)( · [\d.]+ (bytes|KB|MiB) used)?$/.test(storage), true, `storage "${storage}"`);
  });

  await check("menu bar: View, Emulator goes to the Emulator page", async () => {
    await role("menuitem", "View").click();
    await role("menuitem", "Emulator").click();
    await heading("Emulator").waitFor();
    expect(await hash(), "#/emulator", "address");
    expect(await page.title(), "Emulator · Tecos Workbench", "title");
    expect((await current()).join("|"), "Emulator", "current page");
  });

  await check("menu bar: by keyboard, Card then ArrowRight to View, Enter on Cards", async () => {
    // A menu that has just closed hands focus back to its own trigger a moment
    // later, so Card is focused until focus stays there.
    for (let tries = 1; ; tries += 1) {
      await role("menuitem", "Card").focus();
      await sleep(250);
      if ((await page.evaluate(() => document.activeElement?.textContent?.trim())) === "Card") break;
      if (tries === 8) throw new Error("focus doesn't stay on Card");
    }
    await page.keyboard.press("Enter");
    await page.getByRole("menu").waitFor();
    await page.keyboard.press("ArrowRight");
    await role("menuitem", "Open the Viewer").waitFor();
    // The View menu takes focus from its trigger a moment after it opens.
    await page.waitForFunction(() => document.activeElement?.closest("[role=menu]"));
    await page.keyboard.press("ArrowDown");
    await focusIs(/^Cards$/);
    await page.keyboard.press("Enter");
    await heading("Cards").waitFor();
    expect(await hash(), "#/", "address");
  });

  await check("menu bar: Card, New blank card makes an empty card and opens it", async () => {
    await role("menuitem", "Card").click();
    expect(await role("menuitem", "Export image").getAttribute("aria-disabled"), "true", "Export without a card");
    await role("menuitem", "New blank card").click();
    await heading("Blank card").waitFor();
    await toast("Blank card added");
    const volumes = await role("region", "Volumes").locator("button").allTextContents();
    expect(volumes.join("|"), "A: WORK2 MiBEmpty|B: STORE2 MiBEmpty|C: SYSTEM8 MiBEmpty", "volumes");
    await page.getByText("No files on WORK.").waitFor();
  });

  await check("Create starter card on the Cards page says at once it is under way, then adds a second, under a name of its own, running in the emulator", async () => {
    await role("link", "Cards").first().click();
    await role("button", "Create starter card").click();
    await page.getByTestId("making-starter").waitFor({ timeout: 1000 });
    await page.waitForFunction((text) => document.querySelector("[data-testid=emulator-card]")?.textContent === text, `Emulator: ${starter} 2, running`, { timeout: 30000 });
    await heading("Emulator").waitFor();
    // The checks after this one work on the first starter card, in the emulator as before.
    await role("button", "Change card").click();
    await role("menuitem", starter).click();
    await page.waitForFunction((text) => document.querySelector("[data-testid=emulator-card]")?.textContent === text, `Emulator: ${starter}, running`, { timeout: 30000 });
    await onScreen(/A:SYSTEM>\s*$/, 60000);
    await role("link", "Cards").first().click();
    await heading("Cards").waitFor();
    expect((await names()).length, 3, "three cards");
  });

  await check("table: Name sorts ascending, then descending", async () => {
    await role("button", "Name").click();
    expect((await names()).join("|"), `Blank card|${starter}|${starter} 2`, "ascending");
    await role("button", "Name").click();
    expect((await names()).join("|"), `${starter} 2|${starter}|Blank card`, "descending");
  });

  await check("table: Size sorts by number, not text", async () => {
    await role("button", "Size").click();
    const sizes = await page.locator("tbody tr td:nth-child(3)").allTextContents();
    expect(sizes.join("|"), "13 MiB|29 MiB|29 MiB", "ascending sizes");
  });

  await check("table: a row checkbox selects that row", async () => {
    await role("checkbox", "Select Blank card").click();
    expect(await selection(), "1 of 3 selected", "count");
    expect(await page.locator("tr", { hasText: "Blank card" }).getAttribute("data-state"), "selected", "row state");
  });

  await check("table: the header checkbox shows some, then selects all and none", async () => {
    const all = role("checkbox", "Select all");
    expect(await all.getAttribute("data-state"), "indeterminate", "some selected");
    await all.click();
    expect(await selection(), "3 of 3 selected", "all");
    await all.click();
    expect(await selection(), "0 of 3 selected", "none");
  });

  await check("drop-down: keyboard opens a row's commands, Escape closes, focus returns", async () => {
    const trigger = role("button", `Commands for ${starter} 2`);
    await trigger.focus();
    await page.keyboard.press("Enter");
    await page.getByRole("menu").waitFor();
    await page.keyboard.press("Escape");
    await page.getByRole("menu").waitFor({ state: "detached" });
    expect(await trigger.evaluate((el) => el === document.activeElement), true, "focus on trigger");
  });

  await check("dialog: Rename from a row opens with focus inside, and Tab stays inside", async () => {
    await rowCommand(`${starter} 2`, "Rename…");
    const dialog = role("dialog", "Rename card");
    await dialog.waitFor();
    for (let i = 0; i < 6; i++) {
      await page.keyboard.press("Tab");
      expect(await dialog.evaluate((d) => d.contains(document.activeElement)), true, `focus inside after ${i + 1} tabs`);
    }
  });

  await check("dialog: Escape closes it without a change", async () => {
    await page.keyboard.press("Escape");
    await page.getByRole("dialog").waitFor({ state: "detached" });
    expect((await names()).includes(`${starter} 2`), true, "name kept");
  });

  await check("dialog: a new name and Enter renames the card", async () => {
    await rowCommand(`${starter} 2`, "Rename…");
    const input = role("textbox", "Card name");
    await input.fill("Arcade");
    await input.press("Enter");
    await page.getByRole("dialog").waitFor({ state: "detached" });
    await role("link", "Arcade").waitFor();
  });

  if (process.env.CHECK_SCREENSHOT) {
    await role("checkbox", "Select Arcade").click();
    await page.screenshot({ path: process.env.CHECK_SCREENSHOT });
    await role("checkbox", "Select Arcade").click();
  }

  // The exported image, kept as a file: Playwright hands a file to the page by
  // its path, where a buffer would cross the protocol as base64.
  const exported = join(scratch, "Arcade.img");
  await check("Export image saves the card as NAME.img, a Tecos card of its own size", async () => {
    const file = await download(() => rowCommand("Arcade", "Export image"));
    expect(file.suggestedFilename(), "Arcade.img", "file name");
    copyFileSync(await file.path(), exported);
    const bytes = readFileSync(exported);
    expect(bytes.length, 12 * 1_048_576, "bytes");
    expect(bytes.subarray(0, 8).toString("latin1"), "TECOSVOL", "magic");
  });

  await check("Import image adds a card from a file, and refuses a file that isn't a card", async () => {
    // Playwright takes paths or buffers in one call, not both.
    const notes = join(scratch, "notes.img");
    writeFileSync(notes, "not a card");
    await page.getByTestId("import-chooser").setInputFiles([
      exported,
      notes,
    ]);
    await role("link", "Arcade 2").waitFor();
    expect(await page.locator("tr", { hasText: "Arcade 2" }).locator("td:nth-child(5)").textContent(), "An imported file", "came from");
    await toast("notes.img isn't a Tecos card");
  });

  await check("a file dropped on the page is imported, or refused with the reason", async () => {
    await drop(page.locator("main > div").first(), [{ name: "photo.img", text: "JFIF" }]);
    await toast("photo.img isn't a Tecos card");
  });

  await check("Duplicate copies a card under a name of its own", async () => {
    await rowCommand("Arcade", "Duplicate");
    await role("link", "Arcade copy").waitFor();
    expect(await page.locator("tr", { hasText: "Arcade copy" }).locator("td:nth-child(5)").textContent(), `Based on ${starter}Latest`, "came from");
  });

  let arcade;
  await check("a card's name opens its page: its volumes, and drive A's files", async () => {
    arcade = await idOf("Arcade");
    await role("link", "Arcade").click();
    await heading("Arcade").waitFor();
    expect(await hash(), `#/cards/${arcade}`, "address");
    expect(await page.title(), "Arcade · Tecos Workbench", "title");
    expect((await current()).join("|"), "Arcade", "current page");
    const volumes = await role("region", "Volumes").locator("button").allTextContents();
    expect(volumes.map((v) => v.split(/\d MiB/)[0]).join("|"), "A: SYSTEM|B: WORK|ASM|BASIC|CMDR|TED|TAS", "volumes");
    await role("region", "Files").getByRole("heading", { name: /^SYSTEM/ }).waitFor();
    const system = await files();
    for (const name of ["SHELL.COM", "STARTUP.CMD", "TAS.COM", "LIVE.SVC", "HELLO.COM", "HELLO.TBG"]) expect(system.includes(name), true, name);
    for (const name of ["TBUG.SVC", "TEA.COM"]) expect(system.includes(name), false, name);
  });

  await check("choosing a volume shows its files", async () => {
    await role("region", "Volumes").getByRole("button", { name: /^BASIC/ }).click();
    await role("region", "Files").getByRole("heading", { name: /^BASIC/ }).waitFor();
    expect((await files()).includes("CAVERNS.BAS"), true, "CAVERNS.BAS");
  });

  await check("a file downloads with its bytes as Tecos built them", async () => {
    await role("region", "Volumes").getByRole("button", { name: /^A: SYSTEM/ }).click();
    const file = await download(() => rowCommand("TAS.COM", "Download"));
    expect(file.suggestedFilename(), "TAS.COM", "name");
    const bytes = readFileSync(await file.path());
    const built = tecos("TAS.COM");
    expect(bytes.length, Math.ceil(built.length / 128) * 128, "whole records");
    expect(bytes.subarray(0, built.length).equals(built), true, "the bytes");
  });

  await check("Upload adds files to the volume in CP/M names, and the card keeps three versions", async () => {
    await role("region", "Volumes").getByRole("button", { name: /^B: WORK/ }).click();
    const chooser = page.getByTestId("upload-chooser");
    for (const name of ["hello.txt", "one.bas", "two.bas"]) {
      await chooser.setInputFiles({ name, mimeType: "text/plain", buffer: Buffer.from(`${name}\r\n`) });
      await role("region", "Files").getByText(name.toUpperCase(), { exact: true }).waitFor();
    }
    expect((await files()).join("|"), "HELLO.TXT|ONE.BAS|TWO.BAS", "files");
    expect(await versions(arcade), 3, "versions kept");
  });

  await check("a name CP/M can't hold is refused, saying why", async () => {
    await page.getByTestId("upload-chooser").setInputFiles({ name: "much-too-long.text", mimeType: "text/plain", buffer: Buffer.from("x") });
    await toast("much-too-long.text can't go on the card");
    expect((await files()).length, 3, "nothing added");
  });

  await check("files dropped on the file list are added to the volume", async () => {
    await drop(role("region", "Files"), [{ name: "drop.bas", text: "10 PRINT 1\r\n" }]);
    await role("region", "Files").getByText("DROP.BAS", { exact: true }).waitFor();
  });

  await check("a text file goes on as CP/M text and comes off as it went in, by the Viewer's rule", async () => {
    await role("region", "Volumes").getByRole("button", { name: /^ASM/ }).click();
    await page.getByTestId("upload-chooser").setInputFiles({ name: "lf.bas", mimeType: "text/plain", buffer: Buffer.from("10 PRINT 1\n20 END\n") });
    await role("region", "Files").getByText("LF.BAS", { exact: true }).waitFor();
    const take = async () => {
      const file = await download(() => rowCommand("LF.BAS", "Download"));
      return readFileSync(await file.path()).toString("latin1");
    };
    expect(await take(), "10 PRINT 1\n20 END\n", "by file");
    await role("combobox", "Copy as").selectOption("raw");
    const raw = await take();
    expect(raw.startsWith("10 PRINT 1\r\n20 END\r\n\x1a"), true, "on the card");
    expect(raw.length, 128, "one record");
    await role("combobox", "Copy as").selectOption("auto");
    await role("region", "Volumes").getByRole("button", { name: /^B: WORK/ }).click();
  });

  await check("Delete asks first, then removes the selected files", async () => {
    await role("checkbox", "Select HELLO.TXT").click();
    await role("checkbox", "Select ONE.BAS").click();
    expect(await page.getByTestId("file-selection").textContent(), "2 selected", "selection");
    await role("region", "Files").getByRole("button", { name: "Delete…" }).click();
    await role("dialog", "Delete 2 files?").waitFor();
    await role("button", "Delete").click();
    await toast("2 files deleted");
    await page.getByRole("dialog").waitFor({ state: "detached" });
    expect((await files()).join("|"), "DROP.BAS|TWO.BAS", "files left");
  });

  await check("the library and its changes are there after a reload", async () => {
    await page.reload();
    await heading("Arcade").waitFor();
    await role("region", "Volumes").getByRole("button", { name: /^B: WORK/ }).click();
    expect((await files()).join("|"), "DROP.BAS|TWO.BAS", "files after reload");
  });

  await check("Back and Forward move between pages", async () => {
    await role("link", "Cards").first().click();
    await heading("Cards").waitFor();
    await page.goBack();
    await heading("Arcade").waitFor();
    await page.goForward();
    await heading("Cards").waitFor();
  });

  await check("Delete asks first, then removes the selected cards and clears the selection", async () => {
    await role("checkbox", "Select Arcade copy").click();
    await role("checkbox", "Select Blank card").click();
    await role("button", "Delete…").click();
    await role("dialog", "Delete 2 cards?").waitFor();
    await role("button", "Delete").click();
    await toast("2 cards deleted");
    expect((await names()).sort().join("|"), `Arcade|Arcade 2|${starter}`, "cards left");
    expect(await selection(), "0 of 3 selected", "selection");
  });

  await check("a row's Open command goes to that card", async () => {
    await rowCommand("Arcade 2", "Open");
    await heading("Arcade 2").waitFor();
  });

  await check("an address typed in opens its page directly", async () => {
    await page.goto(`${base}#/cards/${arcade}`);
    await heading("Arcade").waitFor();
    await page.goto(`${base}#/emulator`);
    await heading("Emulator").waitFor();
  });

  await check("Run in emulator puts the card in and Tecos boots from it", async () => {
    // A load with no page opens the last page visited, which may be the Emulator.
    await page.goto(base);
    await role("link", "Cards").first().click();
    await heading("Cards").waitFor();
    await rowCommand("Arcade", "Run in emulator");
    await heading("Emulator").waitFor();
    await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent === "Emulator: Arcade, running");
    await onScreen(/A:SYSTEM>/, 60000);
    expect(await page.getByTestId("keys").textContent(), "Keys: TEC-1G", "keys");
  });

  await check("typed keys reach Tecos, which reads the card's own files", async () => {
    await command("DIR B:");
    await onScreen(/^(?=[\s\S]*DROP\.BAS)(?=[\s\S]*TWO\.BAS)[\s\S]*free on B:WORK\s+A:SYSTEM>/);
  });

  await check("keys belong to the page while a menu has focus, and to the TEC-1G after a click on the screen", async () => {
    await role("button", "Change card").click();
    await page.getByRole("menu").waitFor();
    expect(await page.getByTestId("keys").textContent(), "Keys: page", "keys in the menu");
    const before = await screen();
    await page.keyboard.press("Escape");
    await page.getByRole("menu").waitFor({ state: "detached" });
    await page.locator("canvas[aria-label='VDP screen']").click();
    expect(await page.getByTestId("keys").textContent(), "Keys: TEC-1G", "keys after a click");
    expect(await screen(), before, "the menu's keys didn't reach Tecos");
  });

  await check("what Tecos writes is saved into the run's version, and shows on the card's page", async () => {
    await command("COPY B:TWO.BAS B:THREE.BAS");
    await onScreen(/A:SYSTEM>\s*$/);
    await page.waitForFunction(() => document.querySelector("[data-testid=saving]").textContent === "Saved", null, { timeout: 15000 });
    expect(await versions(arcade) <= 3, true, "versions kept");
    await role("link", "Files").click();
    await heading("Arcade").waitFor();
    await role("region", "Volumes").getByRole("button", { name: /^B: WORK/ }).click();
    await role("region", "Files").getByText("THREE.BAS", { exact: true }).waitFor({ timeout: 10000 });
  });

  await check("the card in the emulator can't be deleted, and its page says it is in the emulator", async () => {
    await page.getByTestId("in-emulator").waitFor();
    expect(await emulatorCard(), "Emulator: Arcade, running", "the machine kept running on another page");
    await role("link", "Cards").first().click();
    await rowCommand("Arcade", "Delete…");
    await role("button", "Delete").click();
    await toast("Delete failed");
    expect((await names()).includes("Arcade"), true, "card kept");
  });

  await check("CD moves a drive, and both pages show the volume where the machine has it", async () => {
    await role("link", "Emulator").first().click();
    await heading("Emulator").waitFor();
    await onScreen(/A:SYSTEM>\s*$/);
    await command("CD C:BASIC");
    await onScreen(/A:SYSTEM>\s*$/);
    // The Files link's title lists the drives as the machine has them.
    await page.waitForFunction(() => document.querySelector("[data-testid=drives]").title.includes("C: BASIC"), null, { timeout: 5000 }).catch(async () => {
      throw new Error(`drives: "${await page.getByTestId("drives").getAttribute("title")}"`);
    });
    await role("link", "Files").click();
    await heading("Arcade").waitFor();
    await role("region", "Volumes").getByRole("button", { name: /^C: BASIC/ }).waitFor();
  });

  await check("a file added to the running card goes on at Tecos's prompt, and the machine resets", async () => {
    await role("region", "Volumes").getByRole("button", { name: /^B: WORK/ }).click();
    // Upload… takes files once Tecos waits at its prompt, as a visitor sees it.
    await page.waitForFunction(() => [...document.querySelectorAll("button")].some((b) => b.textContent === "Upload…" && !b.disabled), null, { timeout: 30000 });
    await page.getByTestId("upload-chooser").setInputFiles({ name: "note.txt", mimeType: "text/plain", buffer: Buffer.from("hello\n") });
    await toast("NOTE.TXT added to WORK");
    await role("region", "Files").getByText("NOTE.TXT", { exact: true }).waitFor();
    await role("link", "Emulator").first().click();
    await heading("Emulator").waitFor();
    await page.waitForFunction(() => document.querySelector("pre[aria-label^='Serial terminal']").textContent.includes("[reset]"));
    await onScreen(/A:SYSTEM>\s*$/, 60000);
    await command("DIR B:");
    await onScreen(/NOTE\.TXT[\s\S]*free on B:WORK\s+A:SYSTEM>/);
  });

  await check("Power cycle gives the card's own drives again", async () => {
    await role("button", "Power cycle").click();
    await page.waitForFunction(() => !document.querySelector("[data-testid=drives]").title.includes("C: BASIC"), null, { timeout: 30000 });
    await onScreen(/A:SYSTEM>/, 60000);
  });

  await check("the Emulator page shows the machine as it was left", async () => {
    await role("link", "Emulator").first().click();
    await heading("Emulator").waitFor();
    await onScreen(/A:SYSTEM>/);
    expect(await page.locator("pre[aria-label^='Serial terminal']").textContent().then((t) => t.includes("[power on]")), true, "serial kept");
  });

  await check("Pause stops the machine and Run starts it again", async () => {
    await role("button", "Pause").click();
    await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent.endsWith("paused"));
    expect(await page.getByTestId("speed").textContent(), "paused", "speed");
    await role("button", "Run").click();
    await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent.endsWith("running"));
  });

  // The pane on top of the left column, and how many times the machine has powered on.
  const topLeft = () => page.evaluate(() => document.querySelector("[data-testid=glcd-spot], [data-testid=vdp-spot]").dataset.testid);
  const powerOns = () => page.locator("pre[aria-label^='Serial terminal']").textContent().then((t) => t.split("[power on]").length - 1);

  await check("CON GLCD, CON LCD and CON VDP move the console, its pane opens and comes to the top; the GLCD's dots change as an LCD's do", async () => {
    // The GLCD's dots, read at their centres: how many are dark, and how many are part way, as an LCD's dots are while they change.
    const dots = () =>
      page.evaluate(() => {
        const canvas = document.querySelector("[data-testid=glcd]");
        const step = canvas.width / 134;
        const data = canvas.getContext("2d").getImageData(0, 0, canvas.width, canvas.height).data;
        let dark = 0;
        let between = 0;
        for (let y = 0; y < 64; y += 1)
          for (let x = 0; x < 128; x += 1) {
            const at = (Math.floor((y + 3.5) * step) * canvas.width + Math.floor((x + 3.5) * step)) * 4;
            const red = data[at];
            if (red < 40) dark += 1;
            else if (red < 170) between += 1;
          }
        return { dark, between };
      });
    expect(await topLeft(), "vdp-spot", "the VDP on top");
    await page.getByTestId("vdp").click();
    await command("con glcd");
    await consoleOn(page, "glcd");
    expect(await topLeft(), "glcd-spot", "the GLCD on top");
    expect(await paneOpen(page, "glcd"), "true", "the GLCD's pane");
    // CON clears the GLCD, then its prompt comes, at the ROM's pace.
    const deadline = Date.now() + 10000;
    let settled = await dots();
    while (settled.dark <= 100 && Date.now() < deadline) settled = await dots();
    expect(settled.dark > 100, true, `Tecos's text in the dots (${settled.dark} dark)`);
    await page.getByTestId("glcd").click();
    await page.keyboard.type("dir", { delay: 30 });
    await page.waitForFunction(
      () => {
        const canvas = document.querySelector("[data-testid=glcd]");
        const step = canvas.width / 134;
        const data = canvas.getContext("2d").getImageData(0, 0, canvas.width, canvas.height).data;
        for (let y = 0; y < 64; y += 1)
          for (let x = 0; x < 128; x += 1) {
            const red = data[(Math.floor((y + 3.5) * step) * canvas.width + Math.floor((x + 3.5) * step)) * 4];
            if (red >= 40 && red < 170) return true;
          }
        return false;
      },
      null,
      { timeout: 5000, polling: "raf" },
    );
    await page.keyboard.press("Backspace");
    await page.keyboard.press("Backspace");
    await page.keyboard.press("Backspace");
    await command("con lcd");
    await consoleOn(page, "lcd");
    await lcdPrompt(page);
    await page.getByTestId("lcd").click();
    await command("con vdp");
    await consoleOn(page, "vdp");
    expect(await topLeft(), "vdp-spot", "the VDP back on top");
    await onScreen(/A:SYSTEM>\s*$/, 60000);
  });

  await check("the next start follows the console: after CON LCD, CON GLCD or CON VDP a power cycle starts on that display", async () => {
    // Tecos's prompt on each display, read from that display.
    const promptOn = {
      lcd: () => lcdPrompt(page, 60000),
      glcd: () => untilGlcd(page, (lines) => isPrompt(lines.at(-1)?.trimEnd()), "Tecos's prompt on the GLCD"),
      vdp: () => onScreen(/A:SYSTEM>\s*$/, 60000),
    };
    let on = "vdp";
    for (const display of ["lcd", "glcd", "vdp"]) {
      await page.getByTestId(on).click();
      await command(`con ${display}`);
      await consoleOn(page, display);
      await promptOn[display]();
      // The old machine's prompt stays on the display until the new one starts.
      const before = await powerOns();
      await role("button", "Power cycle").click();
      await page.waitForFunction(
        (n) => document.querySelector("pre[aria-label^='Serial terminal']").textContent.split("[power on]").length - 1 > n,
        before,
        { timeout: 30000 },
      );
      await consoleOn(page, display);
      await promptOn[display]();
      on = display;
    }
  });

  await check("Change card powers off, puts the other card in and powers on", async () => {
    await role("button", "Change card").click();
    await role("menuitem", "Arcade 2").click();
    await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent === "Emulator: Arcade 2, running", null, { timeout: 30000 });
    await onScreen(/A:SYSTEM>/, 60000);
    await page.goto(`${base}#/cards/${arcade}`);
    await heading("Arcade").waitFor();
    expect(await page.getByTestId("in-emulator").count(), 0, "Arcade is free again");
  });

  await check("a card that can't be saved asks before it goes: Export image hands over its bytes, Keep it in keeps it, and Discard unsaved changes lets it go", async () => {
    // Storage refuses every write from here, as a full or broken one does.
    await page.evaluate(() => {
      globalThis.realPut = IDBObjectStore.prototype.put;
      IDBObjectStore.prototype.put = () => {
        throw new DOMException("The quota has been exceeded.", "QuotaExceededError");
      };
    });
    try {
      await role("link", "Emulator").first().click();
      await heading("Emulator").waitFor();
      await page.getByTestId("vdp").click();
      await command("COPY A:STARTUP.CMD B:KEPT.CMD");
      await onScreen(/A:SYSTEM>\s*$/);
      await page.waitForFunction(() => document.querySelector("[data-testid=saving]").textContent === "Not saved", null, { timeout: 15000 });
      await role("button", "Change card").click();
      await role("menuitem", "Arcade").click();
      const dialog = page.getByRole("dialog");
      await dialog.getByRole("heading", { name: "Arcade 2 isn't saved" }).waitFor();
      const file = await download(() => dialog.getByRole("button", { name: "Export image", exact: true }).click());
      // The export is the card as it is now: the copy the library refused is on it.
      const image = new Uint8Array(readFileSync(await file.path()));
      const info = parseContainer(image);
      const volume = (drive) => {
        const v = findVolume(info, drive);
        return new CpmVolume(volumePayload(image, v), v.g);
      };
      expect(image.length, 12 * 1_048_576, "exported bytes");
      expect(Buffer.from(volume("B").read("KEPT.CMD")).equals(Buffer.from(volume("A").read("STARTUP.CMD"))), true, "KEPT.CMD, as copied");
      await sleep(500);
      expect(await page.locator("[data-sonner-toast]").filter({ hasText: "Export failed" }).count(), 0, "an export whose bookkeeping failed isn't a failed export");
      await dialog.getByRole("button", { name: "Keep it in", exact: true }).click();
      await dialog.waitFor({ state: "detached" });
      expect(await emulatorCard(), "Emulator: Arcade 2, running", "kept in");
      await role("button", "Change card").click();
      await role("menuitem", "Power off and take the card out").click();
      await dialog.getByRole("button", { name: "Discard unsaved changes", exact: true }).click();
      await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent === "Emulator: no card", null, { timeout: 15000 });
      expect(await page.locator("pre[aria-label^='Serial terminal']").textContent().then((t) => t.includes("[power off: unsaved changes discarded]")), true, "serial says so");
      // Storage works again, and the card goes back in as the library kept it.
      await page.evaluate(() => {
        IDBObjectStore.prototype.put = globalThis.realPut;
      });
      await role("button", "Put in the card used last").click();
      await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent === "Emulator: Arcade 2, running", null, { timeout: 30000 });
      await onScreen(/A:SYSTEM>\s*$/, 60000);
      await command("DIR B:");
      await onScreen(/free on B:WORK\s+A:SYSTEM>\s*$/);
      expect((await screen()).includes("KEPT.CMD"), false, "the discarded change is gone");
    } finally {
      await page.evaluate(() => {
        IDBObjectStore.prototype.put = globalThis.realPut;
      });
    }
  });

  await check("Power off takes the card out", async () => {
    await page.goto(`${base}#/emulator`);
    await role("button", "Change card").click();
    await role("menuitem", "Power off and take the card out").click();
    await page.waitForFunction(() => document.querySelector("[data-testid=emulator-card]").textContent === "Emulator: no card");
    await role("button", "Put in the card used last").waitFor();
  });

  await check("an unknown card or address says so and leads back to the cards", async () => {
    await page.goto(`${base}#/cards/nope`);
    await heading("Not found").waitFor();
    expect((await page.locator("main p").first().textContent()).includes("nope"), true, "names the card");
    await page.goto(`${base}#/nowhere`);
    await heading("Not found").waitFor();
    await role("link", "Back to the cards").click();
    await heading("Cards").waitFor();
  });

  await check("the ROM font's notices ship beside the page and inline in it", async () => {
    const beside = await (await fetch(`${base}FONT-NOTICES.txt`)).text();
    expect(beside, readFileSync(new URL("../../tec-os/dist/FONT-NOTICES.txt", import.meta.url), "utf8"), "FONT-NOTICES.txt");
    expect((await page.locator("#font-notices pre").textContent()) === beside, true, "inline");
  });

  await check("the page has its icon, beside it as SVG, ICO and a touch icon, where a browser asks for one", async () => {
    const icons = await page.evaluate(() => [...document.querySelectorAll("link[rel=icon], link[rel=apple-touch-icon]")].map((l) => l.href));
    expect(icons.length, 3, "icon links");
    for (const href of [...icons, `${base}favicon.ico`]) {
      const response = await fetch(href);
      expect(response.status, 200, href);
      expect((await response.arrayBuffer()).byteLength > 100, true, `${href} has bytes`);
    }
  });

  await check("no errors while driving the pages", async () => {
    expect(errors.length, 0, `errors ${errors.join(" | ")}`);
  });
} catch (error) {
  // A failure outside any one check still ends with the results so far.
  record(false, `the run stopped: ${error.message.split("\n")[0]}`);
} finally {
  await browser?.close();
  rmSync(scratch, { recursive: true, force: true });
  server.kill();
}

const failed = results.filter(([ok]) => !ok).length;
console.log(`${results.length - failed} of ${results.length} passed`);
process.exit(failed ? 1 : 0);
