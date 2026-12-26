// The TEC-1G running Tecos, as the Viewer runs it, made a plain module: one
// machine for as long as the page is open, whatever page is shown. The
// Emulator page attaches its screens, front panel and serial console with
// attach() and lets them go with detach(); the machine keeps running between.
// Components read its state with subscribe() and snapshot().
//
// The machine runs a card from the library. Starting a card saves it as a new
// version, and the run's writes are saved into that version, so the version
// from before the run is kept. While a card is in the emulator nothing else
// changes it (WB-5); Change card powers off, puts the other card in and powers
// on.

import { getMatrixCombosForAscii } from "@jhlagado/debug80-runtime/platforms/tec1g/matrix-keymap";
import { serializeTec1gUpdateFromRuntimeState } from "@jhlagado/debug80-runtime/platforms/tec1g/update-controller";
import { Machine, symbolsFromD8 } from "@tecos/host/machine.mjs";
import { prepareCard } from "@tecos/host/card.mjs";
import { parseContainer } from "@tecos/tools/lib/container.mjs";
import { keyInput, keyText, pumpKeys, queueInput, resetKeys } from "@core/keys.mjs";
import { Persistence } from "@core/persistence.mjs";
import { bindGuestProfile, GuestCacheObserver } from "@core/guest-cache.mjs";
import { isText80, renderText80, renderVdp } from "@core/vdp.mjs";
import { createLcdRenderer } from "@core/lcd.mjs";
import { beginRun, cardToRun, endRun, provideRunningImage, readImage, saveRun } from "@/cards/store";
import { STARTER_MS, starterCard, starterRecipe } from "@/tecos/card";
import { LIBRARY } from "@/edition";

const CPU_HZ = 4_000_000;
const PREFIX = LIBRARY;
const memoryProfile = { ram96: false, windowRam: true, mains: 2, expands: 2 };

function localStorageGet(key) {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}
function localStorageSet(key, value) {
  try {
    localStorage.setItem(key, value);
  } catch {
    // The choice holds for this session.
  }
}

const savedWidth = localStorageGet(`${PREFIX}.width`);
// The display Tecos starts on: where the console last was, and the VDP on a
// first visit. The board has all three. A choice saved as "tms", the VDP's
// earlier name here, is the VDP.
const storedDisplay = localStorageGet(`${PREFIX}.display`);
const savedDisplay = storedDisplay === "tms" ? "vdp" : storedDisplay;
const state = {
  width: ["32", "40", "80"].includes(savedWidth) ? savedWidth : "40",
  display: ["lcd", "glcd", "vdp"].includes(savedDisplay) ? savedDisplay : "vdp",
  console: null, // The display Tecos's console is on: "lcd", "glcd" or "vdp".
  consoleSeen: null, // The display read last, and since when: { display, since }.
  prepareProblem: null, // Why the card in now couldn't be prepared, as shown.
  refused: null, // { message, run, discard }: why RUN stays in, its changes unsaved, and the request again without them.
  saved: null, // The running card's bytes as the library last stored them.
  machine: null,
  observer: null,
  starter: null, // { key, card }: the starter card this site serves, built once for each recipe.
  card: null, // The running image.
  run: null, // { id, version, name }: the library card in the machine.
  driveCount: 3,
  volumes: [], // The running card's volumes: { index, label, drive }.
  drives: null, // Each drive's volume as the machine last had it, from DRVIDX.
  lifecyclePending: 0,
  machineGeneration: 0,
  running: true,
  serialSeen: 0,
  serialText: "",
  escape: 0,
  problem: null,
  mhz: null,
  speedWindow: 0, // Counts the one-second windows the speed is measured over, so each measurement can be told apart.
  started: false,
  choice: 0, // The request still choosing the card used last, or a new starter card, while no later request has come.
  asked: 0, // Requests to change what is in the emulator, counted, so a choice made late gives way.
};

// ---- What components see

const listeners = new Set();
let shown = null;

function guestText() {
  const matched = state.machine && state.observer?.machine === state.machine && state.observer.image === state.card;
  const status = matched ? state.observer.status() : null;
  let text = "Guest cache: state unavailable";
  if (status?.supported && state.machine && !state.lifecyclePending && status.sample) {
    text = `Guest cache: ${status.current ? "" : "last check: "}${status.sample.count} pending blocks`;
  } else if (status && !status.supported) text = "Guest cache: unavailable for this firmware or memory profile";
  if (status?.error) text += ". Guest write error observed; application files may be incomplete";
  else if (status?.resolvedPending) text += ". Earlier pending-write report resolved";
  return text;
}

function saveText() {
  if (!state.card) return "";
  const status = persistence.status();
  if (status.failure) return "Not saved";
  if (status.saved) return "Saved";
  if (status.saving) return "Saving…";
  return "Unsaved";
}

/** Why the card isn't saved, when saving failed: worth an alert. */
function saveFailure() {
  const status = state.card ? persistence.status() : null;
  if (!status?.failure) return null;
  return `The card isn't saved in this browser${status.failures >= 3 ? ", again" : ""}: ${status.failure}. ${status.saving ? "Retrying." : "It is still in memory: Export image keeps a copy."}`;
}

/**
 * The drives A: to C: and the volume on each: as the running machine has
 * them, after CD has moved them, or else as the card mounts them at power-on.
 */
function driveList() {
  const live = state.drives && !state.drives.some((i) => i > state.volumes.length) ? state.drives : null;
  const list = [];
  for (let d = 0; d < state.driveCount; d += 1) {
    const letter = String.fromCharCode(65 + d);
    const volume = live ? state.volumes[live[d] - 1] : state.volumes.find((v) => v.drive === letter);
    if (volume) list.push({ drive: letter, index: volume.index, label: volume.label });
  }
  return { list, live: Boolean(live) };
}

/** Whether a file can be copied to the card now: Tecos is at its prompt with nothing pending (WB-6). */
const editable = () => Boolean(state.machine && !state.lifecyclePending && liveDrives(state.machine));

// BDOS 3 waits on the hardware reader, independently of CON.
// The host console queue waits for a different ROM input loop.
function readingSerial(m) {
  return Boolean(m && m.pc >= m.symbols.get("BRDWT") && m.pc < m.symbols.get("BRDRX"));
}

function compute() {
  const drives = driveList();
  return {
    card: state.run ? { id: state.run.id, name: state.run.name } : null,
    drives: drives.list,
    liveDrives: drives.live,
    editable: editable(),
    reader: readingSerial(state.machine),
    power: state.machine ? "on" : state.lifecyclePending || (state.choice && state.choice === state.asked) ? "starting" : "off",
    running: state.running,
    mhz: state.mhz,
    speedWindow: state.speedWindow,
    width: state.width,
    display: state.display,
    console: state.console ?? state.display,
    guest: guestText(),
    saving: saveText(),
    saveFailure: saveFailure(),
    // Asked about until the user keeps the card in.
    refused: state.refused?.discard ? state.refused.message : null,
    problem: state.problem,
  };
}

/** Tell subscribers if anything they see has changed. */
function publish() {
  const next = compute();
  if (shown && JSON.stringify(next) === JSON.stringify(shown)) return;
  shown = next;
  listeners.forEach((listener) => listener());
}

export function subscribe(listener) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

export function snapshot() {
  return (shown ??= compute());
}

function problem(text) {
  state.problem = text;
  publish();
}

// ---- Machine lifecycle

const persistence = new Persistence({
  write: async (image) => {
    const run = state.run;
    if (!run) throw new Error("no card in the emulator");
    await saveRun(run.id, run.version, image);
    // Persistence hands the write its own copy, which nothing changes after.
    if (state.run === run) state.saved = image;
  },
  changed: () => {
    // The card kept in for want of a save may go once its changes are saved.
    if (state.refused && savedLast()) clearRefusal();
    publish();
  },
});
let turn = Promise.resolve();

// Enqueue the entire request before it can read a card.
// Execution suppression is separate from the user's Pause/Run choice.
function lifecycle(fn) {
  state.observer?.invalidate();
  state.lifecyclePending++;
  persistence.beginLifecycle();
  publish();
  const run = turn.then(fn);
  turn = run.catch(() => {});
  return run.finally(() => {
    state.lifecyclePending--;
    persistence.endLifecycle();
    publish();
  });
}

async function fetchBytes(url) {
  const response = await fetch(url, { cache: "no-cache" });
  if (!response.ok) throw new Error(`${url}: HTTP ${response.status}`);
  return new Uint8Array(await response.arrayBuffer());
}

let rom = null;
async function loadRom() {
  rom ??= (async () => {
    const [bytes, labels] = await Promise.all([
      fetchBytes("roms/tecos.rom"),
      fetch("roms/tecos.symbols.json", { cache: "no-cache" }).then((r) => r.json()),
    ]);
    const map = symbolsFromD8({ symbols: labels });
    return { rom: bytes, symbols: map, cacheBinding: await bindGuestProfile(bytes, map) };
  })();
  try {
    return await rom;
  } catch (error) {
    rom = null;
    throw error;
  }
}

/** RECIPE with only the volumes the running card has, the ones a refresh can write to. */
function forCard(recipe) {
  const has = new Set(state.volumes.map((v) => v.label.toUpperCase()));
  const lacks = new Set(recipe.volumes.map((v) => v.label).filter((label) => !has.has(label)));
  return {
    ...recipe,
    volumes: recipe.volumes.filter((v) => !lacks.has(v.label)),
    components: recipe.components.map((c) => ({ ...c, files: c.files.filter((f) => !lacks.has(f.drive)) })),
  };
}

/**
 * The starter card this site serves, with the volumes the running card has,
 * built once for each recipe, or null with a note if it can't be had within
 * STARTER_MS. It is null with no note if the two share no volume. Its recipe is fetched at every
 * power-on, so a page open across a release builds the new one. A build past
 * the deadline is abandoned: its downloads are aborted, and whatever it
 * finishes with is never kept or used.
 */
async function currentStarter() {
  const abort = new AbortController();
  let timer;
  const deadline = new Promise((_, fail) => {
    timer = setTimeout(() => {
      const error = new Error(`it took longer than ${STARTER_MS / 1000} seconds`);
      abort.abort(error);
      fail(error);
    }, STARTER_MS);
  });
  const build = (async () => {
    const recipe = forCard(await starterRecipe(abort.signal));
    const key = JSON.stringify(recipe);
    if (state.starter?.key === key) return state.starter;
    return { key, card: recipe.volumes.length ? await starterCard(recipe, abort.signal) : null };
  })();
  build.catch(() => {}); // A build that loses the race fails or finishes unheard.
  try {
    state.starter = await Promise.race([build, deadline]);
    return { starter: state.starter.card, note: null };
  } catch (error) {
    return {
      starter: null,
      note: `The Workbench couldn't build the current starter card (${error.message}), so this card's programs weren't brought up to date. The next power-on tries again.`,
    };
  } finally {
    clearTimeout(timer);
  }
}

async function powerOnNow(options) {
  const staged = state.card.slice();
  // Power on brings the card's programs and services up to the starter
  // card's and sets its display line. Its sources, its own files and its
  // choice of shell stay as they are.
  const { starter, note: unfetched } = await currentStarter();
  const loaded = await loadRom();
  // Fence old frame continuations before preparation or publication.
  state.machine = null;
  state.machineGeneration++;
  // Tecos names the VDP board "tms".
  const prepared = prepareCard(staged, options.display === "vdp" ? "tms" : options.display, options.width, starter);
  if (prepared.changed) {
    // Preparation is usable in memory even when browser storage fails.
    await persistence.exclusive(() => {
      persistence.dirty();
      state.card.set(staged);
    });
  }
  const image = state.card;
  const epoch = persistence.epoch;
  const machine = new Machine({
    ...loaded,
    ...memoryProfile,
    sdImage: image,
    // Both displays beside the LCD, as on a board with a VDP card: the ROM's
    // console is the LCD's, GLCD.SVC's the GLCD's and VDP.SVC's the VDP's.
    // STARTUP.CMD says which Tecos starts on, and CON LCD, CON GLCD and CON VDP
    // move it.
    tms: true,
    glcd: true,
    matrix: true,
    onSdWrite: () => {
      if (state.machine === machine && state.card === image && persistence.epoch === epoch) persistence.dirty(image, epoch);
    },
  });
  state.machine = machine;
  state.observer = new GuestCacheObserver(machine, loaded.cacheBinding, memoryProfile, image);
  state.width = options.width;
  // The console stays where it was until the new start settles on a display.
  state.console ??= state.display;
  state.consoleSeen = null;
  state.display = options.display;
  state.drives = null;
  state.serialSeen = 0;
  appendSerial("\n[power on]\n");
  for (const words of [prepared.problem, prepared.note, unfetched]) if (words) appendSerial(`[${words}]\n`);
  // Why the card didn't start where it was asked shows on the page, not only on the serial terminal.
  if (state.problem && state.problem === state.prepareProblem) state.problem = null;
  state.prepareProblem = prepared.problem;
  if (prepared.problem) state.problem = prepared.problem;
  render(machine);
}

/** Why the running card can't be let go: its last changes aren't saved. RUN is the run refused. */
class Unsaved extends Error {
  constructor(message, run) {
    super(message);
    this.run = run;
  }
}

/** Whether the last save that completed holds the running card's last change. */
const savedLast = () => persistence.matches(persistence.completed);

function sameBytes(a, b) {
  if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i += 1) if (a[i] !== b[i]) return false;
  return true;
}

/**
 * Whether the library holds the running card's bytes: they are the last save
 * that completed, or the same bytes as it, as after a write of what was there
 * already. A failed write of bytes that never became the card's, such as a
 * refused upload, leaves them held.
 */
const libraryHasCard = () => savedLast() || Boolean(state.saved && state.card && sameBytes(state.saved, state.card));

/** Say why the card stays in, and keep the request to make again without its changes. */
function refuse(error, discard) {
  state.refused = { message: error.message, run: error.run, discard };
  problem(error.message);
}

/** Stop asking about a refusal, and stop saying it. */
function clearRefusal() {
  if (!state.refused) return;
  if (state.problem === state.refused.message) state.problem = null;
  state.refused = null;
}

/**
 * Save what the machine has written, then let the card go. A card whose
 * changes can't be saved stays in, running, and the page says why: letting
 * it go would lose them. It goes once a save succeeds, or when DISCARD, the
 * run in the emulator, is to go without them.
 */
async function powerOffNow(discard = null) {
  const run = state.run;
  if (run) {
    await persistence.autosave();
    if (discard !== run && !libraryHasCard()) {
      throw new Unsaved(`${run.name} isn't saved in this browser (${persistence.status().failure ?? "its last changes are still to save"}), so it stays in the emulator until it is. Export image keeps a copy.`, run);
    }
  }
  const lost = Boolean(run) && discard === run && !libraryHasCard();
  state.machine = null;
  state.observer = null;
  state.machineGeneration++;
  if (run) {
    endRun(run.id);
    appendSerial(lost ? "\n[power off: unsaved changes discarded]\n" : "\n[power off]\n");
  }
  clearRefusal();
  state.run = null;
  state.card = null;
  state.saved = null;
  state.volumes = [];
  state.drives = null;
  persistence.adopt(null);
}

/**
 * Whether a request to let DISCARD go without its changes has outlived it:
 * another card, or another run of the same card, is in the emulator now.
 * Such a request does nothing.
 */
function outlived(discard) {
  if (!discard || discard === state.run) return false;
  if (state.refused?.run === discard) clearRefusal();
  return true;
}

/**
 * Power off, put card ID in, or the card used last, and power on. DISCARD,
 * a run, lets that run go even with changes the library doesn't have, and
 * makes the request nothing once another run is in. The card used last is
 * chosen outside the lifecycle turns, so a starter card still downloading on
 * a first visit holds nothing up, and a request made meanwhile goes ahead of
 * it.
 */
export function insert(id = null, { discard = null } = {}) {
  state.started = true;
  const ask = ++state.asked;
  if (id) return insertNow(id, discard);
  state.choice = ask;
  publish();
  return cardToRun()
    .then(
      (card) => (ask === state.asked ? insertNow(card.id, discard) : undefined),
      (error) => {
        if (ask === state.asked) problem(`The card couldn't be started: ${error.message}`);
      },
    )
    .finally(() => {
      if (state.choice === ask) state.choice = 0;
      publish();
    });
}

function insertNow(id, discard) {
  const options = { width: state.width, display: state.display };
  return lifecycle(async () => {
    if (outlived(discard)) return;
    await powerOffNow(discard);
    // A card that can't be read or isn't a Tecos card is refused before its
    // run begins, so it gains no version and stays as it was.
    parseContainer(await readImage(id));
    const run = await beginRun(id);
    try {
      state.run = { id, version: run.version, name: run.name };
      state.card = run.image;
      // The bytes the library holds, for telling a write of the same bytes from a change.
      state.saved = run.image.slice();
      const info = parseContainer(run.image);
      state.driveCount = info.drives || 3;
      state.volumes = info.volumes.map((v) => ({ index: v.index, label: v.label, drive: v.drive }));
      persistence.adopt(state.card, { stored: true });
      state.problem = null;
      await powerOnNow(options);
    } catch (error) {
      // The card goes back to the library, so it can be changed or deleted.
      state.machine = null;
      state.run = null;
      state.card = null;
      state.saved = null;
      state.volumes = [];
      persistence.adopt(null);
      endRun(id);
      throw error;
    }
    startLoop();
  }).catch((error) =>
    error instanceof Unsaved ? refuse(error, () => insert(id, { discard: error.run })) : problem(`The card couldn't be started: ${error.message}`),
  );
}

/** Power off and let the card go back to the library; DISCARD, a run, lets that run go without unsaved changes. */
export function powerOff({ discard = null } = {}) {
  state.asked++;
  return lifecycle(async () => {
    if (outlived(discard)) return;
    await powerOffNow(discard);
  }).catch((error) =>
    error instanceof Unsaved ? refuse(error, () => powerOff({ discard: error.run })) : problem(`Power off failed: ${error.message}`),
  );
}

/**
 * Make the refused Change card or Power off again, losing the unsaved changes
 * of the run it was refused for. The page stops asking at once, so it is made
 * once, and it does nothing if that run has gone.
 */
export function discardUnsaved() {
  const refused = state.refused;
  if (!refused?.discard) return Promise.resolve();
  if (refused.run !== state.run) {
    clearRefusal();
    publish();
    return Promise.resolve();
  }
  state.refused = { ...refused, discard: null };
  publish();
  return refused.discard();
}

/** Keep the card in after a refusal: the page stops asking, and still says why. */
export function keepCard() {
  if (!state.refused) return;
  state.refused = { ...state.refused, discard: null };
  publish();
}

/** Start the card used last, unless a card is in already or on its way. */
export function start() {
  if (state.started) return;
  state.started = true;
  void insert();
}

/** Power cycle, or a restart for a new width or display: RAM is lost, the card kept. */
function powerCycleWith(options) {
  return lifecycle(async () => {
    if (!state.card) throw new Error("no card in the emulator");
    await powerOnNow(options);
  }).then(
    () => {
      localStorageSet(`${PREFIX}.width`, options.width);
      localStorageSet(`${PREFIX}.display`, options.display);
    },
    (error) => problem(`Not restarted: ${error.message}`),
  );
}

export const powerCycle = () => powerCycleWith({ width: state.width, display: state.display });
export const setWidth = (width) => powerCycleWith({ width, display: state.display });
export const setDisplay = (display) => powerCycleWith({ width: state.width, display });

function resetNow() {
  state.observer?.reset();
  state.machineGeneration++;
  if (state.machine) resetKeys(state.machine);
  try {
    state.machine?.reset();
  } catch (error) {
    state.machine = null;
    throw error;
  }
  appendSerial("\n[reset]\n");
  if (state.machine) render(state.machine);
}

/** The reset button: RAM and the card keep their contents. */
export function reset() {
  return lifecycle(resetNow).catch((error) => problem(`Reset failed: ${error.message}`));
}

/**
 * The display Tecos's console is on, as Tecos's Machine reads it from CONDEV:
 * "lcd", "glcd" or "vdp". Null for the serial terminal, which leaves the
 * displays where they were, and while it can't be read: while Tecos is busy,
 * as it is starting up, or with EXPAND 1 in the window.
 */
/**
 * The page follows the console once Tecos has held it on one display for
 * STEADY ms while waiting for input, so a start doesn't flash through the
 * displays its STARTUP.CMD passes. The next start follows it too: where CON or
 * a card's own STARTUP.CMD puts the console is where the next start goes.
 */
const STEADY = 300;
function followConsole(shown, now, m) {
  if (!shown) return;
  if (shown !== state.consoleSeen?.display) {
    state.consoleSeen = { display: shown, since: now };
    return;
  }
  if (now - state.consoleSeen.since < STEADY) return;
  if (shown !== state.console) state.console = shown;
  if (shown === "vdp") followWidth(m);
  if (shown !== state.display) {
    state.display = shown;
    localStorageSet(`${PREFIX}.display`, shown);
  }
}

function consoleDisplay(m) {
  if (!m.waitingForInput() || m.sysCtrl & 0x04) return null;
  const shown = m.consoleDisplay();
  return ["lcd", "glcd", "vdp"].includes(shown) ? shown : null;
}

/**
 * The VDP console's columns, as CON VDP 80, 40 or 32 set them (VWID): the
 * next power-on writes the same in STARTUP.CMD.
 */
function followWidth(m) {
  let columns;
  try {
    columns = String(m.read(m.sym("VWID")));
  } catch {
    return;
  }
  if (!["32", "40", "80"].includes(columns) || columns === state.width) return;
  state.width = columns;
  localStorageSet(`${PREFIX}.width`, columns);
}

/**
 * Each drive's volume, A: to C:, as M has it: a descriptor index plus one, 0
 * for none. CD changes them, and a reset keeps them, so the card's own mounts
 * can be out of date. Null when they can't be read: before startup, or while
 * a program has EXPAND 1 in the window that holds them. TN_MOUNT removes the
 * old selection before publishing the new one, and a frame may end between
 * those writes, so the mapping is read only while Tecos waits for input.
 */
function liveDrives(m) {
  const at = m.symbols.get("DRVIDX");
  const pos = m.symbols.get("STPOS");
  if (!m.waitingForInput() || at === undefined || pos === undefined || m.sysCtrl & 0x04 || m.read(pos) < 0x80) return null;
  return Array.from({ length: state.driveCount }, (_, d) => m.read(at + d));
}

/**
 * Change the running card as the Viewer's Copy file does (WB-6): only while
 * Tecos waits at its prompt, when it has written what it was writing; the
 * change is saved, then the machine resets, as a reset clears Tecos's block
 * cache. RAM work a program hasn't put on the card is lost, as on the board.
 * CHANGE takes a copy of the card's bytes and gives the changed bytes back.
 */
export function editCard(change) {
  return lifecycle(async () => {
    const machine = state.machine;
    if (!state.card || !machine || !liveDrives(machine)) throw new Error("Tecos isn't waiting at its prompt; try again when it is");
    const staged = change(state.card.slice());
    state.machine = null;
    state.machineGeneration++;
    let published = false;
    try {
      await persistence.commit(staged);
      published = true;
      state.machine = machine;
      resetNow();
    } catch (error) {
      if (published) {
        state.machine = null;
        throw new Error(`the card changed, but the machine didn't restart: ${error.message}`);
      }
      state.machine = machine;
      throw error;
    }
  });
}

export function setRunning(running) {
  state.running = running;
  publish();
}

setInterval(() => persistence.autosave(), 2000);

// Export takes a copy of the bytes now, so later writes don't change it.
provideRunningImage(() => state.card?.slice() ?? null);

// ---- Run loop

let last = performance.now();
let cyclesWindow = 0;
let windowStart = last;

// A visible page runs the machine from animation frames. A hidden page gets
// none, so a worker's timer runs it there instead and the machine keeps time.
let looping = false;
let ticker = null;

function frame(now) {
  advance(now);
  requestAnimationFrame(frame);
}

function startLoop() {
  if (looping) return;
  looping = true;
  ticker = new Worker(URL.createObjectURL(new Blob(["setInterval(() => postMessage(0), 20);"], { type: "text/javascript" })));
  ticker.onmessage = () => {
    if (document.hidden) advance(performance.now());
  };
  requestAnimationFrame(frame);
}

function advance(now) {
  const m = state.machine;
  const dt = Math.min(100, now - last);
  last = now;
  if (m && state.running && !state.lifecyclePending) {
    const target = m.cycles + (dt * CPU_HZ) / 1000;
    const deadline = performance.now() + 30;
    const start = m.cycles;
    let n = 0;
    const generation = state.machineGeneration;
    while (m.cycles < target && state.machine === m && state.machineGeneration === generation && !state.lifecyclePending) {
      const observed = state.observer?.machine === m && state.observer.image === state.card ? state.observer : null;
      const pre = observed?.beforeStep();
      m.step();
      if (state.machine === m && state.machineGeneration === generation && observed?.machine === m && observed.image === state.card) observed.afterStep(pre);
      else observed?.invalidate();
      pumpKeys(m);
      if ((++n & 1023) === 0 && performance.now() > deadline) break;
    }
    cyclesWindow += m.cycles - start;
    if (state.machine === m && state.machineGeneration === generation) {
      render(m, now);
      followConsole(consoleDisplay(m), now, m);
      const live = liveDrives(m);
      if (live && live.join() !== state.drives?.join()) state.drives = live;
    }
  }
  view?.lcd.tick(now);
  if (view?.glcd) glcdTick(now);
  if (now - windowStart > 1000) {
    state.mhz = state.machine && state.running ? (cyclesWindow / ((now - windowStart) * 1000)).toFixed(2) : null;
    state.speedWindow++;
    cyclesWindow = 0;
    windowStart = now;
  }
  publish();
}

// ---- Rendering, while the Emulator page is shown

let view = null;

/** An off-screen W by H canvas, its context and an image to draw into it. */
function offscreen(w, h) {
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext("2d");
  return [canvas, ctx, ctx.createImageData(w, h)];
}

// Port 02h segment bits: 0 a, 1 f, 2 g, 3 b, 4 dp, 5 c, 6 e and 7 d.
const SEGMENTS = [
  ["a", 0, "M8 4h20l-3 4H11z"],
  ["f", 1, "M6 6l4 4v14l-4 3z"],
  ["g", 2, "M9 28h18l2 2-2 2H9l-2-2z"],
  ["b", 3, "M30 6v21l-4-3V10z"],
  ["dp", 4, "M32 50a2.5 2.5 0 1 0 0.1 0z"],
  ["c", 5, "M30 33v21l-4-4V36z"],
  ["e", 6, "M6 33l4 3v14l-4 4z"],
  ["d", 7, "M11 52h14l3 4H8z"],
];

function buildDigits(host) {
  host.replaceChildren();
  const digits = [];
  for (let i = 0; i < 6; i += 1) {
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("viewBox", "0 0 36 60");
    for (const [, bit, d] of SEGMENTS) {
      const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
      path.setAttribute("d", d);
      path.setAttribute("class", "seg");
      path.dataset.bit = String(bit);
      svg.appendChild(path);
    }
    host.appendChild(svg);
    digits.push([...svg.querySelectorAll("path")]);
  }
  return digits;
}

function buildLeds(host) {
  host.replaceChildren();
  const leds = [];
  for (let i = 0; i < 64; i += 1) leds.push(host.appendChild(document.createElement("div")));
  return leds;
}

function render(m, now = performance.now()) {
  pullSerial(m);
  if (!view) return;
  const p = serializeTec1gUpdateFromRuntimeState(m.tec1g.state);
  drawVdp(p.tms9918, m.tec1g.state.display.tms9918);
  setGlcd(p.glcd, p.glcdState);
  drawDigits(p.digits);
  drawLeds(p);
  view.lcd.update(p, now);
  const latch = `latch ${hex2(m.sysCtrl)}  window ${m.physicalBank < 0 ? "classic" : `bank ${m.physicalBank}`}  caps ${p.capsLock ? "on" : "off"}`;
  if (view.el.latch.textContent !== latch) view.el.latch.textContent = latch;
}

const hex2 = (v) => v.toString(16).toUpperCase().padStart(2, "0") + "h";

function drawVdp(vdp, device) {
  const { vdpCtx, el } = view;
  if (!vdp?.active) {
    vdpCtx.fillStyle = "#000";
    vdpCtx.fillRect(0, 0, el.vdp.width, el.vdp.height);
    return;
  }
  const snapshot = device.stateSnapshot();
  const r = snapshot.registers;
  vdpCtx.imageSmoothingEnabled = false;
  if (isText80(r)) {
    const [bitmap, ctx, image] = view.wide;
    renderText80(image, snapshot);
    ctx.putImageData(image, 0, 0);
    vdpCtx.drawImage(bitmap, 0, 0, el.vdp.width, el.vdp.height);
    return;
  }
  const [bitmap, ctx, image] = view.vdpBitmap;
  const ownMode = (r[1] & 0x10) !== 0 || ((r[1] & 0x18) === 0 && (r[0] & 0x02) === 0);
  renderVdp(image, snapshot, ownMode ? null : vdp.framebuffer);
  ctx.putImageData(image, 0, 0);
  vdpCtx.drawImage(bitmap, 0, 0, el.vdp.width, el.vdp.height);
}

function drawDigits(digits) {
  for (let i = 0; i < 6; i += 1) {
    const value = digits?.[5 - i] ?? 0; // Index 5 is leftmost.
    for (const path of view.digits[i]) path.classList.toggle("on", (value & (1 << Number(path.dataset.bit))) !== 0);
  }
}

// Display the last complete matrix scan while scanning continues. After 100
// ms without a new scan, display the current latched rows instead.
let ledScan = { id: -1, at: 0, rows: null };
function drawLeds(p) {
  const last = p.matrixScanCycles?.at(-1);
  if (last && last.id !== ledScan.id) ledScan = { id: last.id, at: performance.now(), rows: last.rows };
  const scanning = ledScan.rows && performance.now() - ledScan.at < 100;
  const plane = (name, row) => {
    if (!scanning) return p[name]?.[row] ?? 0;
    const image = ledScan.rows.find((r) => r.row === row);
    return image ? image[{ matrix: "red", matrixGreen: "green", matrixBlue: "blue" }[name]] : 0;
  };
  for (let row = 0; row < 8; row += 1) {
    for (let col = 0; col < 8; col += 1) {
      const bit = 0x80 >> col;
      const r = plane("matrix", row) & bit ? 255 : 0;
      const g = plane("matrixGreen", row) & bit ? 220 : 0;
      const b = plane("matrixBlue", row) & bit ? 255 : 0;
      view.leds[row * 8 + col].style.background = r || g || b ? `rgb(${r},${g},${b})` : "";
    }
  }
}

// The GLCD's look: a pale blue-grey backlight, which shows between the dots,
// and a lit and an unlit dot. The board's is yellow-green; this one is the
// emulator's own.
const GLCD_LOOK = { back: "#bccce8", lit: [30, 38, 86], unlit: [178, 194, 226] };

// An LCD answers slowly: a dot darkens quickly and fades a little more
// slowly, so a change shows for a moment as a ghost. Each dot's shade eases
// toward what the machine set, with these time constants: the panel's feel,
// kept short so it doesn't get in the way of reading.
const GLCD_RISE_MS = 8;
const GLCD_FALL_MS = 22;

/** Take the dots the machine has set as the GLCD's targets; glcdTick shows them. */
function setGlcd(bytes, glcdState) {
  const g = view.glcd;
  const on = glcdState?.displayOn && glcdState?.graphicsOn && bytes;
  for (let row = 0, i = 0; row < 64; row += 1) {
    for (let col = 0; col < 128; col += 1, i += 1) {
      const lit = on && (bytes[row * 16 + (col >> 3)] & (0x80 >> (col & 7))) !== 0 ? 1 : 0;
      if (g.target[i] !== lit) {
        g.target[i] = lit;
        g.settled = false;
      }
    }
  }
}

/**
 * Move each dot's shade toward its target for the time since the last tick,
 * and draw the GLCD's 128 by 64 dots, each a square with the backlight between
 * them. Nothing is drawn once every dot has settled.
 */
function glcdTick(now) {
  const g = view.glcd;
  const step = fitGlcd(view.el.glcd);
  if (g.settled && g.step === step) return;
  const dt = g.at === null ? Infinity : Math.max(0, now - g.at);
  g.at = now;
  g.step = step;
  const rise = 1 - Math.exp(-dt / GLCD_RISE_MS);
  const fall = 1 - Math.exp(-dt / GLCD_FALL_MS);
  const [bitmap, ctx, image] = view.glcdBitmap;
  const { lit, unlit } = GLCD_LOOK;
  const d = image.data;
  let settled = true;
  for (let i = 0, o = 0; i < 8192; i += 1, o += 4) {
    const target = g.target[i];
    let level = g.level[i];
    if (level !== target) {
      level += (target - level) * (target > level ? rise : fall);
      if (Math.abs(target - level) < 0.02) level = target;
      else settled = false;
      g.level[i] = level;
    }
    d[o] = unlit[0] + (lit[0] - unlit[0]) * level;
    d[o + 1] = unlit[1] + (lit[1] - unlit[1]) * level;
    d[o + 2] = unlit[2] + (lit[2] - unlit[2]) * level;
    d[o + 3] = 255;
  }
  g.settled = settled;
  ctx.putImageData(image, 0, 0);
  const { glcdCtx: out, el } = view;
  const edge = GLCD_EDGE * step;
  const width = 128 * step;
  const height = 64 * step;
  out.imageSmoothingEnabled = false;
  out.fillStyle = GLCD_LOOK.back;
  out.fillRect(0, 0, el.glcd.width, el.glcd.height);
  out.drawImage(bitmap, edge, edge, width, height);
  // The backlight between the dots: about a seventh of each dot's pitch.
  const gap = step >= 4 ? Math.max(1, Math.round(step / 7)) : 0;
  if (!gap) return;
  for (let x = edge + step - gap; x < edge + width; x += step) out.fillRect(x, edge, gap, height);
  for (let y = edge + step - gap; y < edge + height; y += step) out.fillRect(edge, y, width, gap);
}

/** The glass around the dots, in dots, as on the module. */
const GLCD_EDGE = 3;

/**
 * Give the GLCD's canvas a whole number of device pixels for each dot, as many
 * as its frame has room for, so every dot and gap is the same size. Returns the
 * dot pitch in canvas pixels.
 */
function fitGlcd(canvas) {
  const frame = canvas.parentElement;
  const ratio = devicePixelRatio || 1;
  const key = `${frame.clientWidth}@${ratio}`;
  if (view.glcdFit?.key === key) return view.glcdFit.step;
  const style = getComputedStyle(frame);
  const room = frame.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
  const dots = 128 + 2 * GLCD_EDGE;
  const step = Math.max(1, Math.floor((room * ratio) / dots));
  view.glcdFit = { key, step };
  if (canvas.width !== step * dots) {
    canvas.width = step * dots;
    canvas.height = step * (64 + 2 * GLCD_EDGE);
    canvas.style.width = `${(step * dots) / ratio}px`;
  }
  return step;
}

// ---- Serial terminal

function pullSerial(m) {
  if (m.serial.length === state.serialSeen) return;
  let text = "";
  for (let i = state.serialSeen; i < m.serial.length; i += 1) {
    const b = m.serial[i];
    if (state.escape) {
      // Skip ESC [ parameters and final byte.
      if (state.escape === 1) state.escape = b === 0x5b ? 2 : 0;
      else if (b >= 0x40 && b <= 0x7e) state.escape = 0;
      continue;
    }
    if (b === 0x1b) state.escape = 1;
    else if (b === 0x0a) text += "\n";
    else if (b === 0x08) text += "\b";
    else if (b >= 0x20 && b < 0x7f) text += String.fromCharCode(b);
  }
  state.serialSeen = m.serial.length;
  appendSerial(text);
}

function appendSerial(text) {
  let s = state.serialText;
  for (const ch of text) s = ch === "\b" ? s.slice(0, -1) : s + ch;
  state.serialText = s.length > 40000 ? s.slice(-30000) : s;
  showSerial();
}

function showSerial() {
  const pre = view?.el.serial;
  if (!pre || pre.textContent === state.serialText) return;
  const atEnd = pre.scrollTop + pre.clientHeight >= pre.scrollHeight - 4;
  pre.textContent = state.serialText;
  if (atEnd) pre.scrollTop = pre.scrollHeight;
}

// ---- Keyboard
// The TEC-1G has one keyboard, and on the Emulator page a key typed while the
// machine has focus is a matrix key, whichever display was clicked: the
// screens, the front panel, or nothing at all. Keys anywhere else belong to
// the page, so the menu bar, dialogs and lists keep theirs (design: Keys). The
// serial terminal and the phone keyboard keep their own. A key goes down at
// keydown and stays down while it is held; once let go it stays down until
// Tecos's scan takes it (keys.mjs). Keys typed together queue.

function onKey(route) {
  return (e) => {
    const input = keyInput(e, route() === "matrix");
    if (input === null || !state.machine) return;
    e.preventDefault();
    if (readingSerial(state.machine) && e.key === "Enter") {
      if (!e.repeat) state.machine.tec1g.queueSerial([13]);
      return;
    }
    if (input.via === "serial" && readingSerial(state.machine)) {
      state.machine.tec1g.queueSerial([...input.text].map(c => c.charCodeAt(0)));
      return;
    }
    queueInput(state.machine, input);
  };
}

// Keys without a character of their own, such as Tab and the arrows, keep the
// Shift or Ctrl held with them, so Shift+Tab, Ctrl+Up and Ctrl+Esc reach a
// program that reads the matrix. F1 to F10 reach it as Fn with a digit, F10 as
// Fn+0, as on the TEC-1G. Page Up, Page Down, Home and End reach it as Fn with
// an arrow.
const FUNCTION_KEY = /^F(10|[1-9])$/;
const MODS = { shift: 0, ctrl: 1, fn: 2 };
const CONTROL_KEYS = new Set(["Tab", "Enter", "Escape", "Backspace", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"]);

/** The matrix key and modifier key event E stands for, its text input to queue, or null. */
function matrixKey(e) {
  const fn = FUNCTION_KEY.exec(e.key),
    space = e.key === " ";
  const input = fn ? { text: fn[1] === "10" ? "0" : fn[1] } : space ? { text: " " } : keyInput(e, true);
  if (!input || input.via === "serial") return input && { input };
  if (input.key !== undefined) return input;
  const combo = getMatrixCombosForAscii(input.text.charCodeAt(0)).find((c) => !c.capsLock && c.modifier !== "alt" && !((space || fn) && c.modifier));
  if (!combo) return null;
  let mod = fn ? MODS.fn : MODS[combo.modifier];
  if (mod === undefined && (space || CONTROL_KEYS.has(e.key))) mod = e.shiftKey ? MODS.shift : e.ctrlKey ? MODS.ctrl : undefined;
  // Fn occupies the normal modifier slot. Commander samples the
  // additional modifier through TN_KEYS after reading the function key.
  const extra = fn ? (e.shiftKey ? MODS.shift : e.ctrlKey ? MODS.ctrl : undefined) : undefined;
  return { key: combo.row * 8 + combo.col, mod, extra };
}

/** Send a Commander key exactly as a physical matrix chord. */
export function commanderKey(key, ctrlKey = false, touch = false, shiftKey = false) {
  if (!view || !state.machine || state.lifecyclePending) return;
  const chord = matrixKey(FUNCTION_KEY.test(key)
    ? { key, ctrlKey: ctrlKey || phone.modifiers.has("Control"), shiftKey: shiftKey || phone.modifiers.has("Shift") }
    : { key, ctrlKey });
  if (!chord || chord.key === undefined) return;
  clearModifiers();
  queueInput(state.machine, chord);
  if (touch) phoneFocus(view.el.lcd, "matrix");
}

/** Whether keys go to the TEC-1G: focus on the machine, or on nothing. */
export function machineHasKeys(target = document.activeElement) {
  if (!view) return false;
  if (!target || target === document.body || target === document.documentElement) return true;
  return view.el.machine.contains(target) && target !== view.el.serial && !target.closest?.("input,select,textarea,button,a,label");
}

function onKeyDown(e) {
  if (!state.machine || !machineHasKeys(e.target)) return;
  if (readingSerial(state.machine) && e.key === "Enter") {
    e.preventDefault();
    if (!e.repeat) state.machine.tec1g.queueSerial([13]);
    return;
  }
  const k = matrixKey(e);
  if (!k) return;
  e.preventDefault();
  if (e.repeat) return; // The matrix doesn't repeat; a key held is one press.
  if (k.input) return queueInput(state.machine, k.input);
  queueInput(state.machine, k);
  Object.assign(state.machine.pending.at(-1), { held: true, phys: e.code }); // Held until its keyup.
}
function onKeyUp(e) {
  const held = state.machine?.pending?.find((p) => p.held && p.phys === e.code);
  if (held) held.held = false;
}
function onBlur() {
  state.machine?.pending?.forEach((p) => {
    p.held = false;
  });
}

// ---- Phones and tablets
// A tap on a screen or the terminal focuses a hidden text field, which brings
// up the touch keyboard; its input goes through onKey for the tapped target.
// The field keeps one space for Backspace to delete; each edit is compared
// and the field reset. Extra buttons supply keys a phone keyboard lacks, and
// the next key clears the selected modifiers.

const phone = { target: "matrix", pointer: "", modifiers: new Set() };
const PHONE_REST = " ";
let phoneSent = PHONE_REST;

function phoneKey(key, ctrlHeld = false, shiftHeld = false) {
  const ctrlKey = ctrlHeld || phone.modifiers.has("Control");
  const shiftKey = shiftHeld || phone.modifiers.has("Shift");
  clearModifiers();
  if (!state.machine || state.lifecyclePending) return;
  if (shiftKey && /^[a-z]$/.test(key)) key = key.toUpperCase();
  const event = { key, ctrlKey, shiftKey, preventDefault() {} };
  // Function keys belong to the board. Serial text keeps its own route.
  if (FUNCTION_KEY.test(key) || (phone.target === "matrix" && (ctrlKey || shiftKey) && !readingSerial(state.machine))) {
    const chord = matrixKey(event);
    if (chord?.key !== undefined) {
      const mod = shiftKey && /^[0-9]$/.test(key) ? MODS.shift : chord.mod;
      queueInput(state.machine, { ...chord, mod });
    }
    return;
  }
  onKey(() => phone.target)(event);
}

function clearModifiers() {
  if (!phone.modifiers.size) return;
  phone.modifiers.clear();
  for (const button of view.el.touchkeys.querySelectorAll("[aria-pressed]")) {
    button.setAttribute("aria-pressed", "false");
  }
}

function phoneRest() {
  const input = view.el.phonekeys;
  input.value = PHONE_REST;
  input.selectionStart = input.selectionEnd = PHONE_REST.length;
  phoneSent = PHONE_REST;
}

// Convert the changed suffix to keys: Backspace for each removed character,
// then each new character. This handles replacements during word composition.
function phoneEdited() {
  const now = view.el.phonekeys.value;
  let same = 0;
  while (same < now.length && same < phoneSent.length && now[same] === phoneSent[same]) same += 1;
  for (let i = same; i < phoneSent.length; i += 1) phoneKey("Backspace");
  for (const ch of now.slice(same)) phoneKey(ch === "\n" || ch === "\r" ? "Enter" : ch);
  phoneSent = now;
}

function phoneFocus(el, target) {
  clearModifiers();
  phone.target = target;
  const input = view.el.phonekeys;
  const box = el.getBoundingClientRect();
  input.style.top = `${box.top + window.scrollY}px`;
  input.style.left = `${box.left + window.scrollX}px`;
  phoneRest();
  input.focus({ preventScroll: true });
  el.after(view.el.touchkeys);
}

/** Add LISTENER for TYPE on TARGET until detach(). */
function listen(target, type, listener) {
  target.addEventListener(type, listener);
  view.off.push(() => target.removeEventListener(type, listener));
}

// ---- Attaching the page

/**
 * Draw into the Emulator page's elements and take keys from it, until detach.
 * EL: { machine, vdp, lcd, glcd, digits, leds, latch, serial, phonekeys, touchkeys }.
 */
export function attach(el) {
  detach();
  view = {
    el,
    off: [],
    vdpCtx: el.vdp.getContext("2d"),
    glcdCtx: el.glcd.getContext("2d"),
    glcd: { target: new Uint8Array(8192), level: new Float32Array(8192), at: null, settled: false, step: 0 },
    vdpBitmap: offscreen(256, 192),
    wide: offscreen(512, 192),
    glcdBitmap: offscreen(128, 64),
    lcd: createLcdRenderer(el.lcd),
    digits: buildDigits(el.digits),
    leds: buildLeds(el.leds),
  };
  listen(document, "keydown", onKeyDown);
  listen(document, "keyup", onKeyUp);
  listen(window, "blur", onBlur);
  listen(el.serial, "keydown", onKey(() => "serial"));
  for (const [target, route] of [[el.vdp, "matrix"], [el.glcd, "matrix"], [el.leds, "matrix"], [el.lcd, "matrix"], [el.serial, "serial"]]) {
    listen(target, "pointerdown", (e) => {
      phone.pointer = e.pointerType;
    });
    listen(target, "click", () => {
      if (phone.pointer === "touch") phoneFocus(target, route);
    });
  }
  const input = el.phonekeys;
  listen(input, "keydown", (e) => {
    if (e.isComposing || e.keyCode === 229) return; // Composition uses input events.
    const ctrlKey = e.ctrlKey || phone.modifiers.has("Control");
    if (!FUNCTION_KEY.test(e.key) && keyText({ key: e.key, ctrlKey, metaKey: e.metaKey, altKey: e.altKey }) === null) return;
    e.preventDefault();
    phoneKey(e.key, e.ctrlKey, e.shiftKey);
  });
  listen(input, "beforeinput", (e) => {
    if (e.isComposing) return;
    if (e.inputType === "insertLineBreak" || e.inputType === "insertParagraph") {
      e.preventDefault();
      phoneKey("Enter");
    }
  });
  listen(input, "input", (e) => {
    phoneEdited();
    if (!e.isComposing) phoneRest();
  });
  listen(input, "compositionend", () => {
    phoneEdited();
    phoneRest();
  });
  for (const button of el.touchkeys.querySelectorAll("button")) {
    listen(button, "mousedown", (e) => e.preventDefault()); // Keep the text field's focus.
    listen(button, "click", () => {
      const key = button.dataset.key;
      if (key === "Control" || key === "Shift") {
        if (phone.modifiers.has(key)) phone.modifiers.delete(key);
        else phone.modifiers.add(key);
        button.setAttribute("aria-pressed", String(phone.modifiers.has(key)));
      } else phoneKey(key);
      if (document.activeElement !== input && phone.pointer === "touch") input.focus({ preventScroll: true });
    });
  }
  showSerial();
  if (state.machine) render(state.machine);
  start();
}

export function detach() {
  if (view) clearModifiers();
  view?.off.forEach((off) => off());
  view = null;
}

// The VDP's text rows, and the GLCD's graphics RAM (16 bytes a row), for the checks.
globalThis.tecos = {
  screen: () => state.machine?.screen() ?? [],
  glcd: () => Array.from(state.machine?.tec1g.state.display.glcdCtrl?.glcd ?? []),
  guest: guestText,
};
