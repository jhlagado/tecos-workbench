// The Preact check (WB-2): drive shadcn/ui's menu bar, dialog, drop-down menu
// and data table in Chromium, by mouse and by keyboard, against the built
// application. Run `npm run build` first. Prints one line per check and exits
// non-zero if any fails. Set CHECK_SCREENSHOT to a file name to keep a picture.
import { spawn } from "node:child_process";
import { setTimeout as sleep } from "node:timers/promises";
import { createRequire } from "node:module";

// Playwright comes from the machine (NODE_PATH), not from this package.
const { chromium } = createRequire(import.meta.url)("playwright");

const port = 4173;
const root = new URL("..", import.meta.url).pathname;
try {
  await fetch(`http://127.0.0.1:${port}/`);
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
      await fetch(`http://127.0.0.1:${port}/`);
      break;
    } catch {
      await sleep(100);
    }
  }
  browser = await chromium.launch();
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  await page.goto(`http://127.0.0.1:${port}/`);
  const log = page.getByTestId("log");
  const logIs = async (text) => expect(await log.textContent(), text, "log");
  // Radix moves focus a frame after a key, as a person never notices; wait
  // for it to land before the next key.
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
  const names = async () =>
    page.locator("tbody tr td:nth-child(2)").allTextContents();

  await check("the page renders with Preact and no errors", async () => {
    await page.getByRole("heading", { name: "Cards", exact: true }).waitFor();
    expect(errors.length, 0, `errors ${errors.join(" | ")}`);
    const usesPreact = await page.evaluate(() => "__k" in document.getElementById("app"));
    expect(usesPreact, true, "Preact's root marker");
  });

  await check("menu bar: a click opens a menu and an item runs", async () => {
    await page.getByRole("menuitem", { name: "Card", exact: true }).click();
    await page.getByRole("menuitem", { name: /New starter card/ }).click();
    await logIs("new starter card");
  });

  await check("menu bar: a submenu opens and its item runs", async () => {
    await page.getByRole("menuitem", { name: "Card", exact: true }).click();
    await page.getByRole("menuitem", { name: "Export", exact: true }).hover();
    await page.getByRole("menuitem", { name: "As .img", exact: true }).click();
    await logIs("export img");
  });

  await check("menu bar: arrows move between menus and Enter runs an item", async () => {
    await page.getByRole("menuitem", { name: "Card", exact: true }).focus();
    await page.keyboard.press("Enter");
    await focusIs(/^New starter card/);
    await page.keyboard.press("ArrowRight");
    await page.getByRole("menuitem", { name: "Select all", exact: true }).waitFor();
    await page.keyboard.press("ArrowDown");
    await focusIs(/^Rename/);
    await page.keyboard.press("ArrowDown");
    await focusIs(/^Select all/);
    await page.keyboard.press("Enter");
    await logIs("select all");
  });

  await check("menu bar: Escape closes a menu", async () => {
    await page.getByRole("menuitem", { name: "Edit", exact: true }).click();
    await page.getByRole("menu").waitFor();
    await page.keyboard.press("Escape");
    await page.getByRole("menu").waitFor({ state: "detached" });
  });

  await check("drop-down: opens, runs an item, and returns focus to its trigger", async () => {
    const trigger = page.getByRole("button", { name: "Card actions", exact: true });
    await trigger.click();
    await page.getByRole("menuitem", { name: "Duplicate", exact: true }).click();
    await logIs("duplicate starter");
    expect(await trigger.evaluate((el) => el === document.activeElement), true, "focus on trigger");
  });

  await check("drop-down: keyboard opens it and Escape closes it", async () => {
    const trigger = page.getByRole("button", { name: "Card actions", exact: true });
    await trigger.focus();
    await page.keyboard.press("Enter");
    await page.getByRole("menu").waitFor();
    await page.keyboard.press("Escape");
    await page.getByRole("menu").waitFor({ state: "detached" });
  });

  await check("dialog: opens from a menu with focus inside, and Tab stays inside", async () => {
    await page.getByRole("menuitem", { name: "Edit", exact: true }).click();
    await page.getByRole("menuitem", { name: "Rename…", exact: true }).click();
    const dialog = page.getByRole("dialog", { name: "Rename card", exact: true });
    await dialog.waitFor();
    for (let i = 0; i < 6; i++) {
      await page.keyboard.press("Tab");
      const inside = await dialog.evaluate((d) => d.contains(document.activeElement));
      expect(inside, true, `focus inside after ${i + 1} tabs`);
    }
  });

  await check("dialog: Escape closes it without a change", async () => {
    await page.keyboard.press("Escape");
    await page.getByRole("dialog").waitFor({ state: "detached" });
    expect((await names()).includes("Starter card"), true, "name kept");
  });

  await check("dialog: typing a name and Enter renames the card", async () => {
    await page.getByRole("button", { name: "Card actions", exact: true }).click();
    await page.getByRole("menuitem", { name: "Rename…", exact: true }).click();
    const input = page.getByRole("textbox", { name: "Card name", exact: true });
    await input.fill("My card");
    await input.press("Enter");
    await page.getByRole("dialog").waitFor({ state: "detached" });
    await logIs("renamed starter to My card");
    expect((await names()).includes("My card"), true, "new name in table");
  });

  await check("table: Name sorts ascending, then descending", async () => {
    await page.getByRole("button", { name: "Name", exact: true }).click();
    expect((await names()).join("|"), "BASIC work|Blank card|Games|My card", "ascending");
    await page.getByRole("button", { name: "Name", exact: true }).click();
    expect((await names()).join("|"), "My card|Games|Blank card|BASIC work", "descending");
  });

  await check("table: Size sorts by number, not text", async () => {
    await page.getByRole("button", { name: "Size", exact: true }).click();
    const sizes = await page.locator("tbody tr td:nth-child(3)").allTextContents();
    expect(sizes.join("|"), "2 MiB|5 MiB|9 MiB|14 MiB", "ascending sizes");
  });

  await check("table: a row checkbox selects that row", async () => {
    await page.getByRole("checkbox", { name: "Select Games", exact: true }).click();
    await logIs("selected games");
    const state = await page.locator("tr", { hasText: "Games" }).getAttribute("data-state");
    expect(state, "selected", "row state");
  });

  await check("table: the header checkbox shows some, then selects all", async () => {
    const all = page.getByRole("checkbox", { name: "Select all", exact: true });
    expect(await all.getAttribute("data-state"), "indeterminate", "some selected");
    await all.click();
    expect((await log.textContent()).split(",").length, 4, "four selected");
    await all.click();
    await logIs("selected none");
  });

  await check("no errors while driving the page", async () => {
    expect(errors.length, 0, `errors ${errors.join(" | ")}`);
  });

  if (process.env.CHECK_SCREENSHOT) {
    await page.getByRole("checkbox", { name: "Select Games", exact: true }).click();
    await page.getByRole("button", { name: "Card actions", exact: true }).click();
    await page.getByRole("menuitem", { name: "Duplicate", exact: true }).waitFor();
    await page.waitForTimeout(400);
    await page.screenshot({ path: process.env.CHECK_SCREENSHOT });
  }
} finally {
  await browser?.close();
  server.kill();
}

for (const [ok, name] of results) console.log(`${ok ? "pass" : "FAIL"}  ${name}`);
const failed = results.filter(([ok]) => !ok).length;
console.log(`${results.length - failed} of ${results.length} passed`);
process.exit(failed ? 1 : 0);
