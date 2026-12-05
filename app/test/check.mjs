// Drive the built application in Chromium, by mouse and by keyboard: the
// shell, its hash routes, and shadcn/ui's menu bar, dialog, drop-down menu and
// data table under Preact (WB-2, WB-19). Run `npm run build` first. Prints one
// line per check and exits non-zero if any fails. Set CHECK_SCREENSHOT to a
// file name to keep a picture of the Cards page.
import { spawn } from "node:child_process";
import { setTimeout as sleep } from "node:timers/promises";
import { createRequire } from "node:module";

// Playwright comes from the machine (NODE_PATH), not from this package.
const { chromium } = createRequire(import.meta.url)("playwright");

const port = 4173;
const base = `http://127.0.0.1:${port}/`;
const root = new URL("..", import.meta.url).pathname;
try {
  await fetch(base);
  console.error(`port ${port} is already serving something; stop it first`);
  process.exit(2);
} catch {
  // Free, as it should be.
}
const server = spawn(process.execPath, [`${root}node_modules/vite/bin/vite.js`, "preview", "--port", String(port), "--strictPort"], {
  cwd: root,
  stdio: "ignore",
});

const results = [];
const check = async (name, fn) => {
  try {
    await fn();
    results.push([true, name]);
  } catch (error) {
    results.push([false, `${name}: ${error.message.split("\n")[0]}`]);
  }
};
const expect = (actual, wanted, what) => {
  if (actual !== wanted) throw new Error(`${what}: got ${JSON.stringify(actual)}, wanted ${JSON.stringify(wanted)}`);
};

let browser;
try {
  for (let i = 0; i < 50; i++) {
    try {
      await fetch(base);
      break;
    } catch {
      await sleep(100);
    }
  }
  browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));

  const role = (r, name) => page.getByRole(r, { name, exact: true });
  const heading = (name) => role("heading", name);
  const hash = () => page.evaluate(() => location.hash);
  const selection = () => page.getByTestId("selection").textContent();
  const names = () => page.locator("tbody tr td:nth-child(2)").allTextContents();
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

  await page.goto(base);

  await check("the Cards page is the front page, rendered by Preact with no errors", async () => {
    await heading("Cards").waitFor();
    expect(await page.title(), "Cards · Tecos Workbench", "title");
    expect((await current()).join("|"), "Cards", "current page in the sidebar");
    expect(await page.evaluate(() => "__k" in document.getElementById("app")), true, "Preact's root marker");
    expect(errors.length, 0, `errors ${errors.join(" | ")}`);
  });

  await check("the status bar names the emulator's card and the storage state", async () => {
    expect(await page.getByTestId("emulator-card").textContent(), "Emulator: no card", "emulator");
    await page.waitForFunction(() => !document.querySelector("[data-testid=storage-state]").textContent.endsWith("unknown"));
    const storage = await page.getByTestId("storage-state").textContent();
    expect(/^Storage: (persistent|may be cleared)$/.test(storage), true, `storage "${storage}"`);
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
    await role("menuitem", "Card").focus();
    await page.keyboard.press("Enter");
    await page.getByRole("menu").waitFor();
    await page.keyboard.press("ArrowRight");
    await role("menuitem", "Open the Viewer").waitFor();
    await page.keyboard.press("ArrowDown");
    await focusIs(/^Cards$/);
    await page.keyboard.press("Enter");
    await heading("Cards").waitFor();
    expect(await hash(), "#/", "address");
  });

  await check("menu bar: commands not built yet are shown disabled, and Escape closes", async () => {
    await role("menuitem", "Card").click();
    expect(await role("menuitem", "New starter card").getAttribute("aria-disabled"), "true", "disabled");
    await page.keyboard.press("Escape");
    await page.getByRole("menu").waitFor({ state: "detached" });
  });

  await check("table: Name sorts ascending, then descending", async () => {
    await role("button", "Name").click();
    expect((await names()).join("|"), "BASIC work|Blank card|Games|Starter card", "ascending");
    await role("button", "Name").click();
    expect((await names()).join("|"), "Starter card|Games|Blank card|BASIC work", "descending");
  });

  await check("table: Size sorts by number, not text", async () => {
    await role("button", "Size").click();
    const sizes = await page.locator("tbody tr td:nth-child(3)").allTextContents();
    expect(sizes.join("|"), "2 MiB|5 MiB|9 MiB|14 MiB", "ascending sizes");
  });

  await check("table: a row checkbox selects that row", async () => {
    await role("checkbox", "Select Games").click();
    expect(await selection(), "1 of 4 selected", "count");
    expect(await page.locator("tr", { hasText: "Games" }).getAttribute("data-state"), "selected", "row state");
  });

  await check("table: the header checkbox shows some, then selects all and none", async () => {
    const all = role("checkbox", "Select all");
    expect(await all.getAttribute("data-state"), "indeterminate", "some selected");
    await all.click();
    expect(await selection(), "4 of 4 selected", "all");
    await all.click();
    expect(await selection(), "0 of 4 selected", "none");
  });

  await check("drop-down: keyboard opens a row's commands, Escape closes, focus returns", async () => {
    const trigger = role("button", "Commands for Games");
    await trigger.focus();
    await page.keyboard.press("Enter");
    await page.getByRole("menu").waitFor();
    await page.keyboard.press("Escape");
    await page.getByRole("menu").waitFor({ state: "detached" });
    expect(await trigger.evaluate((el) => el === document.activeElement), true, "focus on trigger");
  });

  await check("dialog: Rename from a row opens with focus inside, and Tab stays inside", async () => {
    await role("button", "Commands for Games").click();
    await role("menuitem", "Rename…").click();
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
    expect((await names()).includes("Games"), true, "name kept");
  });

  await check("dialog: a new name and Enter renames the card", async () => {
    await role("button", "Commands for Games").click();
    await role("menuitem", "Rename…").click();
    const input = role("textbox", "Card name");
    await input.fill("Arcade");
    await input.press("Enter");
    await page.getByRole("dialog").waitFor({ state: "detached" });
    expect((await names()).includes("Arcade"), true, "new name in the table");
  });

  if (process.env.CHECK_SCREENSHOT) {
    await role("checkbox", "Select Arcade").click();
    await page.screenshot({ path: process.env.CHECK_SCREENSHOT });
    await role("checkbox", "Select Arcade").click();
  }

  await check("a card's name opens its page, with the card in the sidebar", async () => {
    await role("link", "Arcade").click();
    await heading("Arcade").waitFor();
    expect(await hash(), "#/cards/games", "address");
    expect(await page.title(), "Arcade · Tecos Workbench", "title");
    expect((await current()).join("|"), "Arcade", "current page");
    await role("region", "Volumes").waitFor();
    await role("region", "Files").waitFor();
  });

  await check("Back and Forward move between pages", async () => {
    await page.goBack();
    await heading("Cards").waitFor();
    await page.goForward();
    await heading("Arcade").waitFor();
  });

  await check("a row's Open command goes to that card", async () => {
    await role("link", "Cards").first().click();
    await role("button", "Commands for BASIC work").click();
    await role("menuitem", "Open").click();
    await heading("BASIC work").waitFor();
    expect(await hash(), "#/cards/basic", "address");
  });

  await check("an address typed in opens its page directly", async () => {
    await page.goto(`${base}#/cards/blank`);
    await heading("Blank card").waitFor();
    await page.goto(`${base}#/emulator`);
    await heading("Emulator").waitFor();
  });

  await check("the Emulator page opens the Viewer at its own address in a new tab", async () => {
    const link = role("link", "Open the Viewer");
    expect(await link.getAttribute("href"), "https://jhlagado.github.io/tecos-viewer/", "href");
    expect(await link.getAttribute("target"), "_blank", "target");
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

  await check("on a phone the sidebar gives way to a bottom bar that navigates", async () => {
    const phone = await browser.newPage({ viewport: { width: 390, height: 844 } });
    phone.on("pageerror", (e) => errors.push(e.message));
    await phone.goto(base);
    await phone.getByRole("heading", { name: "Cards", exact: true }).waitFor();
    const navs = phone.locator("nav[aria-label=Pages]");
    expect(await navs.nth(0).isVisible(), false, "sidebar hidden");
    expect(await navs.nth(1).isVisible(), true, "bottom bar shown");
    await navs.nth(1).getByRole("link", { name: "Emulator", exact: true }).click();
    await phone.getByRole("heading", { name: "Emulator", exact: true }).waitFor();
    await phone.close();
  });

  await check("no errors while driving the pages", async () => {
    expect(errors.length, 0, `errors ${errors.join(" | ")}`);
  });
} finally {
  await browser?.close();
  server.kill();
}

for (const [ok, name] of results) console.log(`${ok ? "pass" : "FAIL"}  ${name}`);
const failed = results.filter(([ok]) => !ok).length;
console.log(`${results.length - failed} of ${results.length} passed`);
process.exit(failed ? 1 : 0);
