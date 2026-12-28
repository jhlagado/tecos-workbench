// Serve the Workbench's build on a free local port, and open it in Chromium
// with a card already in its library and the emulator's display and width
// chosen, as a visitor who had put the card there would have it.

import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { extname, resolve, sep } from "node:path";
import { DIST } from "./assets.mjs";

const TYPES = { ".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".json": "application/json", ".txt": "text/plain" };

/** The library's database and the emulator's settings, as the application names them. */
export const LIBRARY = "tecos-workbench";
/** The planted card's id and name in the library. */
export const PLANTED = { id: "planted", name: "Planted card" };

// Concurrent browser contexts must never receive one another's cards.
const pending = new Map();
let nextImage = 0;

/**
 * Serve app/dist at 127.0.0.1 on the port returned by server.address().port.
 * The card open() is planting is served once at /planted.img. STALL, if given,
 * names the paths whose response sends its headers and a first byte and then never
 * finishes; server.closeAllConnections() ends them. server.stalled lists each
 * such request as { path, opened, closed }, in milliseconds since the epoch,
 * closed staying null until the browser gives the request up. DELAY, if given,
 * holds each response that many milliseconds. server.asked lists every path
 * asked for.
 */
export function serve(options = {}) {
  const { directory = DIST, stall = () => false, delay = 0 } = typeof options === "string" ? { directory: options } : options;
  const stalled = [];
  const asked = [];
  const server = createServer(async (req, res) => {
    const pathname = new URL(req.url, "http://x").pathname;
    asked.push(pathname);
    if (delay) await new Promise((ok) => setTimeout(ok, delay));
    if (stall(pathname)) {
      const request = { path: pathname, opened: Date.now(), closed: null };
      stalled.push(request);
      res.on("close", () => (request.closed = Date.now()));
      res.writeHead(200, { "content-type": "application/octet-stream", "content-length": 1 << 20 });
      res.write(Buffer.of(0));
      return;
    }
    if (req.url === "/__test_setup__") {
      res.writeHead(200, { "content-type": "text/html" });
      res.end("<!doctype html><title>Test setup</title>");
      return;
    }
    const planting = pending.get(req.url);
    if (planting) {
      const body = Buffer.from(planting.buffer, planting.byteOffset, planting.byteLength);
      pending.delete(req.url);
      res.writeHead(200, { "content-type": "application/octet-stream", "content-length": body.length, "cache-control": "no-store" });
      res.end(body);
      return;
    }
    const path = resolve(directory, `.${decodeURIComponent(new URL(req.url, "http://x").pathname)}`);
    const file = path === directory || path.endsWith(sep) ? resolve(path, "index.html") : path;
    try {
      if (!file.startsWith(directory + sep)) throw new Error("outside");
      const body = await readFile(file);
      res.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream" });
      res.end(body);
    } catch {
      res.writeHead(404);
      res.end();
    }
  });
  server.stalled = stalled;
  server.asked = asked;
  return new Promise((ok) => server.listen(0, "127.0.0.1", () => ok(server)));
}

/** Every pane on the Emulator page open, so tests can see and click each display. */
export const ALL_OPEN = { lcd: true, glcd: true, vdp: true, panel: true, serial: true };

/**
 * Put IMAGE in the library as the card used last, choose DISPLAY and WIDTH
 * for the emulator, and open the Workbench at ROUTE (the Emulator page unless
 * given), at the same origin, so the emulator starts the card. SETUP, if
 * given, gets the browser context just before the application opens.
 * REUSESETUPPAGE opens the application in the tab that planted the card.
 * The card goes by the test server's /planted.img. A route in the browser would
 * send it as text over the control channel, in several copies.
 */
export async function open(browser, url, image, display, width, { setup, reuseSetupPage = false, route = "#/emulator", contextOptions } = {}) {
  const context = await browser.newContext(contextOptions);
  const planter = await context.newPage();
  await planter.goto(`${url}__test_setup__`); // Set the origin without running the application.
  const path = `/planted.img?id=${++nextImage}`;
  pending.set(path, image);
  await planter.evaluate(
    async ([display, width, name, card, panes, path]) => {
      localStorage.setItem(`${name}.display`, display);
      localStorage.setItem(`${name}.width`, width);
      localStorage.setItem(`${name}.panes`, JSON.stringify(panes));
      const response = await fetch(path);
      if (!response.ok) throw new Error(`Card setup failed: HTTP ${response.status}`);
      const bytes = await response.arrayBuffer();
      await new Promise((ok, no) => {
        const r = indexedDB.open(name, 1);
        r.onupgradeneeded = () => {
          r.result.createObjectStore("cards", { keyPath: "id" });
          r.result.createObjectStore("versions", { keyPath: ["card", "version"] });
          r.result.createObjectStore("meta");
        };
        r.onerror = () => no(r.error);
        r.onsuccess = () => {
          const tx = r.result.transaction(["cards", "versions", "meta"], "readwrite");
          const now = Date.now();
          tx.objectStore("cards").put({ ...card, origin: "import", size: bytes.byteLength, created: now, lastUsed: now, version: 1 });
          tx.objectStore("versions").put({ card: card.id, version: 1, saved: now, image: bytes });
          tx.objectStore("meta").put(now, "started");
          tx.oncomplete = () => (r.result.close(), ok());
          tx.onerror = () => no(tx.error);
        };
      });
    },
    [display, width, LIBRARY, PLANTED, ALL_OPEN, path],
  ).finally(() => pending.delete(path));
  if (!reuseSetupPage) await planter.close();
  if (setup) await setup(context);
  const page = reuseSetupPage ? planter : await context.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  await page.goto(`${url}${route}`);
  return { context, page, errors, id: PLANTED.id };
}
