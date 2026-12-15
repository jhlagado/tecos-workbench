// Run the Workbench's emulator module, app/src/emulator/emulator.mjs, in Node
// with its lifecycle, saving and run loop real and everything else controlled:
// the library, the machine, the card's preparation, the guest cache, the
// screens and the browser's storage and timers are stand-ins each test can
// replace. Each harness is a fresh copy of the module, so tests share nothing.
//
// The module is bundled as it is, with one addition at its end that hands the
// harness its state and the functions the tests drive; nothing is added to the
// module the application ships.

import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { runInNewContext } from "node:vm";
import { ROOT, fromTecos } from "./root.mjs";

const APP = resolve(ROOT, "app/src");
const ENTRY = resolve(APP, "emulator/emulator.mjs");
// setView attaches a stand-in for the Emulator page's screens.
const INTERNALS = "state, persistence, frame, advance, lifecycle, liveDrives, editable, compute, setView: (v) => { view = v; }";

// Each stand-in reads the harness's current choice when it is called.
const STUBS = {
  "@/cards/store": `const h = () => globalThis.__harness;
    export const beginRun = (...a) => h().store.beginRun(...a);
    export const cardToRun = (...a) => h().store.cardToRun(...a);
    export const endRun = (...a) => h().store.endRun(...a);
    export const provideRunningImage = (...a) => h().store.provideRunningImage(...a);
    export const readImage = (...a) => h().store.readImage(...a);
    export const saveRun = (...a) => h().store.saveRun(...a);`,
  "@/tecos/card": `export const starterCard = (...a) => globalThis.__harness.starterCard(...a);
    export const starterRecipe = (...a) => globalThis.__harness.starterRecipe(...a);`,
  "@tecos/host/machine.mjs": `export class Machine { constructor(options) { return globalThis.__harness.createMachine(options); } }
    export const symbolsFromD8 = (d8) => new Map(d8.symbols.map((s) => [s.name, s.address]));`,
  "@tecos/host/card.mjs": `export const needsStarter = (...a) => globalThis.__harness.needsStarter(...a);
    export const prepareCard = (...a) => globalThis.__harness.prepareCard(...a);`,
  "@core/guest-cache.mjs": `export const bindGuestProfile = async () => null;
    export class GuestCacheObserver { constructor(...a) { return globalThis.__harness.observer(...a); } }`,
  "@core/keys.mjs": `export const keyInput = () => false; export const keyText = () => ""; export const pumpKeys = () => {};
    export const queueInput = () => {}; export const resetKeys = () => {};`,
  "@core/vdp.mjs": `export const isText80 = () => false; export const renderText80 = () => {}; export const renderVdp = () => {};`,
  "@core/lcd.mjs": `export const createLcdRenderer = () => ({ tick() {}, update() {} });`,
  "@jhlagado/debug80-runtime/platforms/tec1g/matrix-keymap": `export const getMatrixCombosForAscii = () => [];`,
  "@jhlagado/debug80-runtime/platforms/tec1g/update-controller": `export const serializeTec1gUpdateFromRuntimeState = () => ({});`,
};

let bundled = null;
async function bundle() {
  if (bundled) return bundled;
  const { build } = fromTecos("esbuild");
  const result = await build({
    entryPoints: [ENTRY],
    bundle: true,
    write: false,
    format: "iife",
    globalName: "__emulator",
    target: "es2022",
    logLevel: "error",
    alias: { "@core": resolve(ROOT, "src"), "@tecos": resolve(ROOT, "tec-os") },
    plugins: [
      {
        name: "harness",
        setup(b) {
          b.onResolve({ filter: /.*/ }, (args) => (args.path in STUBS ? { path: args.path, namespace: "stub" } : undefined));
          b.onLoad({ filter: /.*/, namespace: "stub" }, (args) => ({ contents: STUBS[args.path], loader: "js" }));
          b.onLoad({ filter: /emulator\.mjs$/ }, (args) =>
            args.path === ENTRY ? { contents: `${readFileSync(ENTRY, "utf8")}\nexport const __internals = { ${INTERNALS} };\n`, loader: "js", resolveDir: resolve(APP, "emulator") } : undefined,
          );
        },
      },
    ],
  });
  bundled = result.outputFiles[0].text;
  return bundled;
}

export const gate = () => {
  let release;
  const promise = new Promise((r) => {
    release = r;
  });
  return { promise, release };
};
export const tick = () => new Promise((r) => setImmediate(r));

/**
 * A stand-in machine at Tecos's prompt: DRVIDX gives SYSTEM on A:, and each
 * step takes four cycles.
 */
export function stubMachine(options = {}) {
  return {
    options,
    symbols: new Map([["DRVIDX", 100], ["STPOS", 10]]),
    sysCtrl: 0,
    serial: [],
    cycles: 0,
    drives: [1, 0, 0, 0],
    waitingForInput: () => true,
    consoleDisplay: () => null,
    read(at) {
      return at === 10 ? 0x80 : at >= 100 && at < 104 ? this.drives[at - 100] : 0;
    },
    step() {
      this.cycles += 4;
    },
    reset() {
      this.resets = (this.resets ?? 0) + 1;
    },
    screen: () => [],
  };
}

/**
 * A library holding CARDS, by id, as the emulator's store module sees it:
 * beginRun saves a version, saveRun saves into it. SAVE, if given, stands in
 * for the browser's storage and may wait or throw.
 */
export function stubLibrary(cards, { save = async () => {}, read = async (id) => cards[id] } = {}) {
  const versions = Object.fromEntries(Object.keys(cards).map((id) => [id, 1]));
  const library = {
    running: null,
    saves: [],
    runningImage: null,
    async beginRun(id) {
      const image = await read(id);
      versions[id] += 1;
      library.running = id;
      return { image: image.slice(), version: versions[id], name: `Card ${id}` };
    },
    cardToRun: async () => ({ id: Object.keys(cards)[0] }),
    endRun(id) {
      if (library.running === id) library.running = null;
    },
    provideRunningImage(give) {
      library.runningImage = give;
    },
    readImage: read,
    async saveRun(id, version, image) {
      if (versions[id] !== version) throw new Error("the card is no longer in the library as the emulator started it");
      await save(image, id, version);
      library.saves.push({ id, version, image: image.slice() });
    },
  };
  return library;
}

/**
 * A fresh copy of the emulator module. OVERRIDES replace the stand-ins:
 * store, createMachine, prepareCard, needsStarter, starterRecipe, starterCard,
 * observer, localStorage. Gives the module's exports, its internals, and the timers it
 * set: intervals, by function, and animation frames, which don't run on their own.
 */
export async function emulatorHarness(overrides = {}) {
  const code = await bundle();
  const intervals = [];
  const frames = new Map();
  let id = 0, now = 0;
  const window = new EventTarget();
  const document = Object.assign(new EventTarget(), {
    hidden: false, focused: true, activeElement: null, body: null, documentElement: null,
    hasFocus() { return this.focused; },
  });
  const clock = {
    focus(value) {
      document.focused = value;
      window.dispatchEvent(new Event(value ? "focus" : "blur"));
    },
    hide(value) {
      document.hidden = value;
      document.dispatchEvent(new Event("visibilitychange"));
    },
    page(show) {
      window.dispatchEvent(new Event(show ? "pageshow" : "pagehide"));
    },
    step(time) {
      now = time;
      for (const [key, fn] of [...frames]) if (frames.delete(key)) fn(time);
    },
  };
  const stored = new Map();
  const harness = {
    store: stubLibrary({}),
    createMachine: stubMachine,
    prepareCard: () => ({ changed: false, problem: null, note: null }),
    needsStarter: () => false,
    starterRecipe: async () => null,
    starterCard: async () => {
      throw new Error("no starter card in this test");
    },
    observer: (machine, _binding, _profile, image) => ({ machine, image, beforeStep() {}, afterStep() {}, reset() {}, invalidate() {}, status: () => ({ supported: false }) }),
    localStorage: {
      getItem: (key) => stored.get(key) ?? null,
      setItem: (key, value) => void stored.set(key, value),
    },
    ...overrides,
  };
  const context = {
    __harness: harness,
    console,
    performance: { now: () => harness.now?.() ?? now },
    setInterval: (fn) => intervals.push(fn),
    setTimeout,
    clearTimeout,
    requestAnimationFrame(fn) {
      frames.set(++id, fn);
      return id;
    },
    cancelAnimationFrame: (key) => frames.delete(key),
    window,
    document,
    fetch: async (url) => ({
      ok: true,
      arrayBuffer: async () => new ArrayBuffer(0),
      json: async () => (String(url).endsWith(".json") ? [{ name: "DRVIDX", address: 100 }, { name: "STPOS", address: 10 }] : null),
    }),
    get localStorage() {
      return harness.localStorage;
    },
    Uint8Array,
    ArrayBuffer,
    Error,
    Promise,
  };
  context.globalThis = context;
  runInNewContext(`${code}\nthis.__emulator = __emulator;`, context);
  const emulator = context.__emulator;
  const autosave = () => intervals[0]();
  return { emulator, internals: emulator.__internals, harness, intervals, frames, clock, stored, autosave };
}
