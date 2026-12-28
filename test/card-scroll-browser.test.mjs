import { test } from "node:test";
import assert from "node:assert/strict";
import { fromTecos } from "./lib/root.mjs";
import { web } from "./lib/assets.mjs";
import { serve } from "./lib/serve.mjs";
import { chooseVolume, fileRows, prompt, startOnVdp } from "./lib/workbench.mjs";

test("the running starter card keeps the last TECOS-SRC file in place", async (t) => {
  web();
  const server = await serve();
  t.after(() => server.close());
  const browser = await fromTecos("playwright").chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage({ viewport: { width: 1000, height: 558 } });
  await startOnVdp(page);
  await page.goto(`http://127.0.0.1:${server.address().port}/#/emulator`);
  await prompt(page);
  await page.getByTestId("drives").click();
  await chooseVolume(page, "TECOS-SRC");
  const positions = await fileRows(page).last().evaluate(async (row) => {
    const main = document.querySelector("main");
    await document.fonts.ready;
    main.scrollTop = main.scrollHeight;
    const upload = [...row.closest('[aria-label="Files"]').querySelectorAll("button")]
      .find(button => button.textContent.startsWith("Upload"));
    const samples = new Set(), disabled = new Set();
    const start = performance.now();
    do {
      await new Promise(requestAnimationFrame);
      disabled.add(upload.disabled);
      const bottom = row.getBoundingClientRect().bottom;
      samples.add(JSON.stringify([main.scrollHeight, main.scrollTop, bottom]));
    } while (performance.now() - start < (disabled.size === 2 ? 3000 : 15000));
    return {
      samples: [...samples],
      uploadStates: disabled.size,
      remaining: main.scrollHeight - main.clientHeight - main.scrollTop,
      visible: row.getBoundingClientRect().top >= main.getBoundingClientRect().top &&
        row.getBoundingClientRect().bottom <= main.getBoundingClientRect().bottom,
    };
  });
  assert.equal(positions.uploadStates, 2, "Upload was both enabled and disabled during the scroll check");
  assert.equal(positions.samples.length, 1, positions.samples.join(" vs "));
  assert.ok(Math.abs(positions.remaining) <= 1);
  assert.ok(positions.visible);
});
