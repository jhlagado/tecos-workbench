// The LCD's text in a running Workbench page. The LCD's canvas carries its
// four rows as its text, as the page draws them.

/** The LCD's rows, their trailing blanks trimmed and blank rows dropped. */
export async function lcdScreen(page) {
  const text = await page.evaluate(() => document.querySelector("[data-testid=lcd]")?.textContent ?? "");
  return text
    .split("\n")
    .map((line) => line.replace(/[\s￼]+$/, ""))
    .filter((line) => line.trim());
}

/** Wait until TEST holds for the LCD's rows; WHAT names it in the error. */
export async function untilLcd(page, test, what, timeout = 60_000) {
  const end = Date.now() + timeout;
  for (;;) {
    const lines = await lcdScreen(page);
    if (test(lines)) return lines;
    if (Date.now() > end) throw new Error(`the LCD, waiting for ${what}:\n${lines.join("\n")}`);
    await new Promise((resolve) => setTimeout(resolve, 150));
  }
}

/** A Tecos prompt on its own: A>, A:SYSTEM> and the like. */
export const isPrompt = (line) => /^A(:[A-Z0-9-]+)?>[ ?]*$/.test(line ?? "");
