// The emulator's lifecycle, saving and run loop with controlled I/O: the real
// module, app/src/emulator/emulator.mjs, with a stand-in library, machine and
// browser (lib/emulator-harness.mjs). These carry the Viewer's page tests over
// to the Workbench: a card's changes saved before another goes in, an old
// machine fenced off from the new card, a change to the running card made
// whole or not at all and only at Tecos's prompt, the width and display kept
// between visits, and saving that says when it fails again.

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createContainer, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { buildRecipe } from "../tec-os/tools/lib/recipe.mjs";
import { prepareCard } from "../tec-os/host/card.mjs";
import { emulatorHarness, gate, stubLibrary, tick } from "./lib/emulator-harness.mjs";

const card = () => createContainer([{ geometry: "G2M", label: "SYSTEM", mount: "A" }]);
const fs = (image) => {
  const v = parseContainer(image).volumes[0];
  return new CpmVolume(volumePayload(image, v), v.g);
};
const withFile = (name, bytes = Uint8Array.of(65)) => (image) => (fs(image).write(name, bytes), image);

/** A starter recipe of REVISION with the one volume those cards have. */
const release = (revision) => ({ revision, volumes: [{ geometry: "G2M", label: "SYSTEM", mount: "A" }], components: [] });

/** A harness with card "a" (and "b") in the library, "a" running. */
async function running(options = {}) {
  const { cards = { a: card(), b: card() }, save, ...overrides } = options;
  const store = stubLibrary(cards, { save });
  const h = await emulatorHarness({ store, ...overrides });
  await h.emulator.insert("a");
  assert.equal(h.emulator.snapshot().power, "on");
  return { ...h, store, cards, state: h.internals.state, persistence: h.internals.persistence };
}

// ---- Change card, power on and the old machine

test("a card put in while the running card is still saving goes in after its last changes are saved", async () => {
  const held = gate();
  let first = true;
  const h = await running({
    save: async () => {
      if (first) {
        first = false;
        await held.promise;
      }
    },
  });
  h.persistence.dirty();
  const saving = h.persistence.autosave();
  await tick();
  const changed = h.emulator.insert("b");
  await tick();
  assert.equal(h.state.run.id, "a", "the old card stays in until its save completes");
  held.release();
  await Promise.all([saving, changed]);
  assert.equal(h.state.run.id, "b");
  assert.equal(h.store.saves[0].id, "a", "card a's changes saved");
  assert.equal(h.store.running, "b");
});

test("power-on stops the old machine before it prepares the card, and prepares a copy", async () => {
  const seen = [];
  const h = await running();
  const old = h.state.machine;
  const image = h.state.card;
  h.harness.prepareCard = (staged) => {
    seen.push(h.state.machine);
    assert.notEqual(staged, image, "preparation works on a copy");
    return { changed: true };
  };
  await h.emulator.powerCycle();
  assert.deepEqual(seen, [null]);
  assert.notEqual(h.state.machine, old);
  assert.equal(h.state.machine.options.sdImage, image, "the machine runs the card's own bytes");
});

test("an old machine's write callbacks can't mark the card changed after a power cycle or Change card", async () => {
  const h = await running({ prepareCard: () => ({ changed: true }) });
  const first = h.state.machine;
  await h.emulator.powerCycle();
  const token = h.persistence.token();
  first.options.onSdWrite();
  assert.deepEqual(h.persistence.token(), token, "the old machine is fenced off");
  h.state.machine.options.onSdWrite();
  assert.equal(h.persistence.revision, token.revision + 1, "the current machine's writes count");
  const second = h.state.machine;
  await h.emulator.insert("b");
  const replacement = h.persistence.token();
  second.options.onSdWrite();
  assert.deepEqual(h.persistence.token(), replacement, "card a's machine can't touch card b");
});

test("a card that isn't a Tecos card is refused before its run begins: no new version, and it isn't left in the emulator", async () => {
  const store = stubLibrary({ a: card(), bad: Uint8Array.of(7, 7, 7, 1, 2, 3) });
  let begun = 0;
  const beginRun = store.beginRun;
  store.beginRun = (...a) => ((begun += 1), beginRun(...a));
  const h = await emulatorHarness({ store });
  await h.emulator.insert("bad");
  assert.equal(begun, 0, "no version saved for it");
  assert.equal(store.running, null);
  assert.match(h.emulator.snapshot().problem, /^The card couldn't be started: /);
  assert.equal(h.emulator.snapshot().power, "off");
  await h.emulator.insert("a");
  assert.equal(h.emulator.snapshot().problem, null, "a card that starts clears the problem");
});

test("a card whose power-on fails goes back to the library", async () => {
  const store = stubLibrary({ a: card() });
  const h = await emulatorHarness({
    store,
    prepareCard: () => {
      throw new Error("preparation failed");
    },
  });
  await h.emulator.insert("a");
  assert.equal(store.running, null, "it can be changed or deleted again");
  assert.equal(h.emulator.snapshot().card, null);
  assert.match(h.emulator.snapshot().problem, /preparation failed/);
});

// ---- The starter card's programs

test("power-on hands preparation the starter card, built once for each recipe the site serves", async () => {
  const starters = [];
  const handed = [];
  let recipe = release("47");
  const h = await running({
    starterRecipe: async () => recipe,
    starterCard: async (r) => (starters.push(r.revision), { revision: r.revision }),
    prepareCard: (_bytes, _display, _width, starter) => (handed.push(starter?.revision), { changed: false, problem: null, note: null }),
  });
  await h.emulator.powerCycle();
  await h.emulator.insert("b");
  assert.deepEqual(starters, ["47"], "built once");
  assert.deepEqual(handed, ["47", "47", "47"], "and handed to every power-on");
  recipe = release("48");
  await h.emulator.powerCycle();
  assert.deepEqual(starters, ["47", "48"], "a new release's recipe builds its card");
  assert.deepEqual(handed.at(-1), "48");
});

test("a starter card that can't be built leaves the card's programs to it, says why on the serial terminal and tries again at the next power-on", async () => {
  let fail = true;
  const handed = [];
  const h = await running({
    starterRecipe: async () => {
      if (fail) throw new Error("starter/recipe.json: 503");
      return release("47");
    },
    starterCard: async (r) => ({ revision: r.revision }),
    prepareCard: (_bytes, _display, _width, starter) => (handed.push(starter), { changed: false, problem: null, note: null }),
  });
  assert.deepEqual(handed, [null], "the display alone");
  assert.equal(h.emulator.snapshot().power, "on", "the card still starts");
  assert.match(h.state.serialText, /\[The Workbench couldn't build the current starter card \(starter\/recipe\.json: 503\), so this card's programs weren't brought up to date\. The next power-on tries again\.\]/);
  fail = false;
  await h.emulator.powerCycle();
  assert.deepEqual(handed.at(-1), { revision: "47" });
});

test("a starter card past its deadline is abandoned: the card boots with its own programs, a card switch works, and the late build is never used", async () => {
  const deadlines = [];
  const builds = [];
  const handed = [];
  const store = stubLibrary({ a: card(), b: card() });
  const h = await emulatorHarness({
    store,
    setTimeout: (fn, ms) => (deadlines.push({ fn, ms }), deadlines.length),
    clearTimeout: () => {},
    starterRecipe: async () => release("47"),
    // Each build stalls until the test finishes it.
    starterCard: (_recipe, signal) => new Promise((resolve) => builds.push({ resolve, signal })),
    prepareCard: (_bytes, _display, _width, starter) => (handed.push(starter), { changed: false, problem: null, note: null }),
  });
  const state = h.internals.state;
  const first = h.emulator.insert("a");
  await tick();
  assert.equal(deadlines.length, 1);
  assert.equal(deadlines[0].ms, 15_000, "fifteen seconds for the whole starter card");
  deadlines[0].fn();
  await first;
  assert.equal(h.emulator.snapshot().power, "on", "the machine starts");
  assert.deepEqual(handed, [null], "with the card's own programs");
  assert.ok(builds[0].signal.aborted, "the stalled downloads are aborted");
  assert.match(state.serialText, /\[The Workbench couldn't build the current starter card \(it took longer than 15 seconds\)/);
  builds[0].resolve({ revision: "late" });
  await tick();
  assert.equal(state.starter, null, "the late build isn't kept");
  const second = h.emulator.insert("b");
  await tick();
  deadlines[1].fn();
  await second;
  assert.equal(state.run.id, "b", "the card switch works");
  assert.deepEqual(handed, [null, null], "and the late build is never handed to preparation");
});

test("power-on asks only for the files of volumes the saved card has, so a source volume's that fails can't stop its refresh", async () => {
  const dist = new URL("../tec-os/dist/", import.meta.url);
  const recipe = JSON.parse(readFileSync(new URL("starter.recipe.json", dist), "utf8"));
  const old = card(); // A saved G2M card with only A:SYSTEM.
  const fresh = readFileSync(new URL("files/TED.COM", dist));
  fs(old).write("TED.COM", Uint8Array.of(0xc9));
  const other = createContainer([{ geometry: "G2M", label: "NOTES", mount: "A" }]);
  const asked = [];
  const h = await running({
    cards: { a: old, b: other },
    prepareCard,
    starterRecipe: async () => recipe,
    starterCard: (r) => buildRecipe(r, async (url) => {
      asked.push(url);
      if (/^files\/(CMDR|TED|TAS)\//.test(url)) throw new Error(`${url}: 404`);
      return new Uint8Array(readFileSync(new URL(url, dist)));
    }),
  });
  const system = recipe.components.flatMap((c) => c.files).filter((f) => f.drive === "SYSTEM").map((f) => f.url);
  assert.deepEqual(asked.toSorted(), system.sort(), "SYSTEM's files, each once, and no other");
  assert.ok(fresh.equals(fs(h.state.card).read("TED.COM").subarray(0, fresh.length)), "TED.COM is the starter card's");
  assert.doesNotMatch(h.state.serialText, /couldn't build/);
  asked.length = 0;
  await h.emulator.insert("b");
  assert.deepEqual(asked, [], "a card with none of its volumes asks for nothing");
  assert.doesNotMatch(h.state.serialText, /couldn't build/);
});

test("a preparation that changes the card publishes the prepared bytes to the machine and to the next save", async () => {
  const starter = { revision: "47" };
  const h = await running({
    starterRecipe: async () => release("47"),
    starterCard: async () => starter,
    prepareCard: (bytes, _display, _width, given) => {
      assert.equal(given, starter);
      fs(bytes).write("CMDR.COM", Uint8Array.of(0xc9, 2));
      return { changed: true, problem: null, note: null };
    },
  });
  const image = h.state.card;
  assert.equal(h.state.machine.options.sdImage, image, "the machine runs the card's own image");
  assert.deepEqual(fs(image).read("CMDR.COM").subarray(0, 2), Uint8Array.of(0xc9, 2), "holding the refreshed bytes");
  assert.equal(h.persistence.status().saved, false, "a change to save");
  await h.autosave();
  const saved = h.store.saves.at(-1);
  assert.equal(saved.id, "a");
  assert.deepEqual(fs(saved.image).read("CMDR.COM").subarray(0, 2), Uint8Array.of(0xc9, 2), "the save has the refreshed bytes");
  assert.equal(h.persistence.status().saved, true);
});

// ---- The run loop

test("a frame doesn't step a machine during a lifecycle turn or while paused, and stops when the machine is replaced", async () => {
  let steps = 0;
  const held = gate();
  const h = await running();
  const old = h.state.machine;
  old.step = () => {
    steps += 1;
    old.cycles += 4;
  };
  const pending = h.internals.lifecycle(() => held.promise);
  h.internals.frame(10);
  assert.equal(steps, 0, "suppressed during the turn");
  held.release();
  await pending;
  h.emulator.setRunning(false);
  h.internals.frame(20);
  assert.equal(steps, 0, "paused");
  h.emulator.setRunning(true);
  old.step = () => {
    steps += 1;
    old.cycles += 4;
    h.state.machineGeneration += 1;
  };
  h.internals.frame(30);
  assert.equal(steps, 1, "one step, then the replaced machine's loop ends");
});

test("an observer of another machine or image can't watch steps, and the guest line says the state is unavailable", async () => {
  for (const mismatch of ["machine", "image"]) {
    let observed = 0;
    const h = await running();
    const machine = h.state.machine;
    h.state.observer = {
      machine: mismatch === "machine" ? {} : machine,
      image: mismatch === "image" ? new Uint8Array(1) : h.state.card,
      beforeStep: () => (observed += 1),
      afterStep: () => (observed += 1),
      invalidate() {},
      reset() {},
      status: () => ({ supported: true, error: true, resolvedPending: true, sample: { count: 0 }, current: true }),
    };
    machine.step = () => {
      machine.cycles += 4;
      h.state.machineGeneration += 1;
    };
    h.internals.frame(10);
    assert.equal(observed, 0, mismatch);
    assert.equal(h.emulator.snapshot().guest, "Guest cache: state unavailable");
  }
});

test("Export takes the running card's bytes as they are when asked, which later writes don't change", async () => {
  const h = await running();
  const expected = h.state.card.slice();
  const exported = h.store.runningImage();
  h.state.card.fill(0x5a);
  assert.deepEqual(exported, expected);
  assert.notEqual(exported.buffer, h.state.card.buffer);
});

// ---- Changing the running card (WB-6)

test("the running card is changed whole: saved, then the machine resets", async () => {
  const h = await running();
  await h.emulator.editCard(withFile("GOOD.TXT"));
  assert.ok(fs(h.state.card).find("GOOD.TXT"));
  assert.ok(fs(h.store.saves.at(-1).image).find("GOOD.TXT"), "saved");
  assert.equal(h.state.machine.resets, 1);
  assert.equal(h.persistence.status().saved, true);
});

test("a change that fails leaves the card's bytes and the machine as they were", async () => {
  const h = await running();
  const before = h.state.card.slice();
  const machine = h.state.machine;
  await assert.rejects(
    h.emulator.editCard((image) => {
      withFile("GOOD.TXT")(image);
      fs(image).write("HUGE.DAT", new Uint8Array(2 * 1024 * 1024));
      return image;
    }),
  );
  assert.deepEqual(h.state.card, before);
  assert.equal(h.store.saves.length, 0);
  assert.equal(h.state.machine, machine);
  assert.equal(machine.resets ?? 0, 0);
});

for (const runningIntent of [true, false])
  for (const failure of [null, "save"]) {
    test(`a change keeps Pause or Run as it was (running=${runningIntent}) after ${failure ?? "success"}`, async () => {
      const save = gate();
      let saves = 0;
      let h;
      h = await running({
        save: async () => {
          saves += 1;
          assert.ok(h.state.lifecyclePending, "inside the lifecycle turn");
          assert.equal(h.state.machine, null, "the machine is stopped while it saves");
          await save.promise;
          if (failure) throw new Error("save failed");
        },
      });
      h.emulator.setRunning(runningIntent);
      const before = h.state.card.slice();
      const machine = h.state.machine;
      const pending = h.emulator.editCard(withFile("KEEP.TXT"));
      await tick();
      assert.equal(saves, 1);
      assert.deepEqual(h.state.card, before, "nothing published before the save");
      save.release();
      await (failure ? assert.rejects(pending, /save failed/) : pending);
      assert.equal(h.state.lifecyclePending, 0);
      assert.equal(h.emulator.snapshot().running, runningIntent);
      assert.equal(h.state.machine, machine);
      assert.equal(machine.resets ?? 0, failure ? 0 : 1);
      if (failure) assert.deepEqual(h.state.card, before);
    });
  }

test("changes, a power cycle and Pause made together take their turns in order", async () => {
  const save = gate();
  let writes = 0;
  const h = await running({
    save: async () => {
      writes += 1;
      await save.promise;
    },
  });
  const first = h.emulator.editCard(withFile("FIRST.TXT"));
  const second = h.emulator.editCard(withFile("SECOND.TXT"));
  const power = h.emulator.powerCycle();
  await tick();
  assert.ok(h.state.lifecyclePending);
  h.emulator.setRunning(false);
  assert.equal(h.emulator.snapshot().running, false, "Pause takes effect at once");
  save.release();
  await Promise.all([first, second, power]);
  assert.ok(fs(h.state.card).find("FIRST.TXT"));
  assert.ok(fs(h.state.card).find("SECOND.TXT"));
  assert.equal(writes, 2);
  assert.equal(h.emulator.snapshot().running, false);
  assert.equal(h.state.lifecyclePending, 0);
});

test("a width chosen while a change is saving is applied after the change", async () => {
  const save = gate();
  const prepared = [];
  const h = await running({
    save: async () => save.promise,
    prepareCard: (bytes, _display, width) => {
      prepared.push(width);
      fs(bytes).write("WIDTH.TXT", new TextEncoder().encode(width));
      return { changed: true };
    },
  });
  prepared.length = 0;
  const changed = h.emulator.editCard(withFile("NEW.TXT"));
  await tick();
  const width = h.emulator.setWidth("80");
  await tick();
  assert.deepEqual(prepared, [], "the width waits for the change's turn");
  save.release();
  await changed;
  await width;
  assert.ok(fs(h.state.card).find("NEW.TXT"));
  assert.equal(new TextDecoder().decode(fs(h.state.card).read("WIDTH.TXT")).replace(/\0+$/, ""), "80");
  assert.deepEqual(prepared, ["80"]);
  assert.equal(h.persistence.status().saved, false, "the width's preparation is a new change to save");
});

test("a change is refused, without calling it, while Tecos isn't waiting at its prompt", async () => {
  const h = await running();
  const before = h.state.card.slice();
  let called = 0;
  h.state.machine.waitingForInput = () => false;
  await assert.rejects(
    h.emulator.editCard((image) => ((called += 1), image)),
    /Tecos isn't waiting at its prompt/,
  );
  assert.equal(called, 0);
  assert.equal(h.store.saves.length, 0);
  assert.deepEqual(h.state.card, before);
});

test("a change saved whose reset then fails says the card changed, and the machine stays off", async () => {
  const h = await running();
  h.state.machine.reset = () => {
    throw new Error("reset failed");
  };
  await assert.rejects(h.emulator.editCard(withFile("KEEP.TXT")), /the card changed, but the machine didn't restart: reset failed/);
  assert.ok(fs(h.state.card).find("KEEP.TXT"));
  assert.ok(fs(h.store.saves.at(-1).image).find("KEEP.TXT"));
  assert.equal(h.persistence.status().saved, true);
  assert.equal(h.state.machine, null);
  h.internals.frame(10);
  assert.equal(h.state.machine, null);
});

test("a three-drive card only reads A, B and C from the live drive table", async () => {
  const image = createContainer([
    { geometry: "G2M", label: "WORK", mount: "A" },
    { geometry: "G2M", label: "STORE", mount: "B" },
    { geometry: "G2M", label: "SYSTEM", mount: "C" },
  ], { drives: 3 });
  const h = await running({ cards: { a: image } });
  const m = {
    symbols: new Map([["DRVIDX", 100], ["STPOS", 10]]),
    sysCtrl: 0, waitingForInput: () => true,
    read: (at) => {
      assert.ok(at < 103);
      return at === 10 ? 0x80 : at - 99;
    },
  };
  assert.deepEqual(Array.from(h.internals.liveDrives(m)), [1, 2, 3]);
});

test("the drives aren't read while Tecos moves a volume, so the drop to none between its writes isn't shown", async () => {
  const h = await running();
  let waiting = true;
  const selected = [1, 2, 3, 0];
  const m = { symbols: new Map([["DRVIDX", 100], ["STPOS", 10]]), sysCtrl: 0, waitingForInput: () => waiting, read: (at) => (at === 10 ? 0x80 : selected[at - 100]) };
  assert.deepEqual(Array.from(h.internals.liveDrives(m)), [1, 2, 3, 0]);
  waiting = false;
  selected[0] = 0;
  assert.equal(h.internals.liveDrives(m), null);
  selected[0] = 4;
  assert.equal(h.internals.liveDrives(m), null);
  waiting = true;
  assert.deepEqual(Array.from(h.internals.liveDrives(m)), [4, 2, 3, 0]);
});

test("whether the card takes changes follows the prompt, the drives and lifecycle turns, even while paused", async () => {
  const h = await running();
  h.emulator.setRunning(false);
  const machine = h.state.machine;
  let waiting = true;
  machine.waitingForInput = () => waiting;
  h.internals.frame(10);
  assert.equal(h.emulator.snapshot().editable, true);
  waiting = false;
  h.internals.frame(20);
  assert.equal(h.emulator.snapshot().editable, false, "not between prompts");
  waiting = true;
  const held = gate();
  const pending = h.internals.lifecycle(() => held.promise);
  assert.equal(h.emulator.snapshot().editable, false, "not during a turn, at once");
  held.release();
  await pending;
  assert.equal(h.emulator.snapshot().editable, true, "again when the turn ends, without a step");
  assert.equal(h.emulator.snapshot().running, false);
  h.state.machine = null;
  h.internals.frame(40);
  assert.equal(h.emulator.snapshot().editable, false);
});

// ---- Width and display

async function startup(saved = {}, { readFails = false } = {}) {
  const reads = [];
  const values = new Map(Object.entries(saved).map(([k, v]) => [`tecos-workbench.${k}`, v]));
  const h = await emulatorHarness({
    localStorage: {
      getItem(key) {
        reads.push(key);
        if (readFails) throw new Error("storage unavailable");
        return values.get(key) ?? null;
      },
      setItem(key, value) {
        values.set(key, value);
      },
    },
  });
  assert.equal(reads.filter((k) => k === "tecos-workbench.width").length, 1, "the width read once");
  assert.equal(reads.filter((k) => k === "tecos-workbench.display").length, 1, "the display read once");
  return h.emulator.snapshot();
}

test("a width saved as 32, 40 or 80 is kept; anything else, or none, starts at 40", async () => {
  for (const width of [null, "", "20", "80 ", "garbage"]) assert.equal((await startup(width === null ? {} : { width })).width, "40", String(width));
  for (const width of ["32", "40", "80"]) assert.equal((await startup({ width })).width, width);
});

test("a display saved as lcd, glcd or vdp is kept, with its own width; anything else starts on the VDP, every edition's first display", async () => {
  for (const display of [null, "", "VDP", "GLCD", "LCD", "vdp ", " glcd", "garbage", "40"]) {
    const s = await startup(display === null ? {} : { display });
    assert.equal(s.display, "vdp", String(display));
    assert.equal(s.width, "40");
  }
  for (const display of ["lcd", "vdp", "glcd"])
    for (const width of ["32", "40", "80"]) {
      const s = await startup({ display, width });
      assert.deepEqual([s.display, s.width], [display, width]);
    }
});

test("a display saved as tms, the VDP's earlier name, is the VDP", async () => {
  const s = await startup({ display: "tms", width: "80" });
  assert.deepEqual([s.display, s.width], ["vdp", "80"]);
});

test("storage that can't be read starts on the VDP at 40 columns", async () => {
  const s = await startup({ display: "vdp", width: "80" }, { readFails: true });
  assert.deepEqual([s.display, s.width], ["vdp", "40"]);
});

test("each width chosen is kept for the next visit and prepares the card, even when storage can't keep it", async () => {
  for (const writeFails of [false, true]) {
    const image = card();
    const a = fs(image);
    a.write("STARTUP.CMD", Buffer.from("USER 0\r\n\x1a", "latin1"));
    // The VDP's console is VDP.SVC, which card.mjs requires on the card.
    a.write("VDP.SVC", readFileSync(new URL("../tec-os/dist/files/VDP.SVC", import.meta.url)));
    const writes = [];
    // Started on the VDP, whose width line this is.
    const values = new Map([["tecos-workbench.display", "vdp"]]);
    const h = await running({
      cards: { a: image },
      prepareCard,
      localStorage: {
        getItem: (key) => values.get(key) ?? null,
        setItem(key, value) {
          writes.push([key, value]);
          if (writeFails) throw new Error("storage full");
          values.set(key, value);
        },
      },
    });
    const startup = () => Buffer.from(fs(h.state.card).read("STARTUP.CMD", { text: true })).toString("latin1");
    assert.equal(startup(), "CON VDP 40\nUSER 0\n");
    for (const width of ["32", "80", "40"]) {
      await h.emulator.setWidth(width);
      assert.equal(h.emulator.snapshot().width, width);
      assert.equal(startup(), `CON VDP ${width}\nUSER 0\n`);
      assert.equal(values.get("tecos-workbench.width"), writeFails ? undefined : width);
    }
    assert.deepEqual(
      writes.filter(([k]) => k.endsWith(".width")),
      [["tecos-workbench.width", "32"], ["tecos-workbench.width", "80"], ["tecos-workbench.width", "40"]],
    );
  }
});

// ---- Saving

test("the card is saved one save at a time, and after three failures the page says it again", async () => {
  const held = gate();
  let calls = 0;
  let fail = false;
  const h = await running({
    save: async () => {
      calls += 1;
      if (fail) throw new Error("quota exceeded");
      await held.promise;
    },
  });
  h.persistence.dirty();
  const first = h.autosave();
  await tick();
  h.state.card[0] ^= 1;
  h.persistence.dirty();
  const second = h.autosave();
  assert.equal(calls, 1, "the second waits for the first");
  held.release();
  await Promise.all([first, second]);
  assert.equal(calls, 2);
  fail = true;
  for (let i = 1; i <= 3; i += 1) {
    h.persistence.dirty();
    await h.autosave();
    assert.equal(h.emulator.snapshot().saving, "Not saved");
    assert.match(h.emulator.snapshot().saveFailure, i < 3 ? /^The card isn't saved in this browser: quota exceeded\./ : /^The card isn't saved in this browser, again: quota exceeded\./);
  }
  fail = false;
  h.persistence.dirty();
  await h.autosave();
  assert.equal(h.emulator.snapshot().saving, "Saved", "saved once storage works");
});

test("a card whose changes can't be saved stays in on Change card and Power off, with its bytes and the warning, until a save lets it go", async () => {
  let fail = false;
  const h = await running({
    save: async () => {
      if (fail) throw new Error("quota exceeded");
    },
  });
  const machine = h.state.machine;
  fs(h.state.card).write("MINE.TXT", Uint8Array.of(65));
  fail = true;
  h.persistence.dirty();
  await h.autosave();
  const kept = h.state.card.slice();
  const refusal = /^Card a isn't saved in this browser \(quota exceeded\), so it stays in the emulator until it is\. Export image keeps a copy\.$/;
  for (const leave of [() => h.emulator.insert("b"), () => h.emulator.powerOff()]) {
    await leave();
    assert.equal(h.state.run.id, "a", "the card stays in");
    assert.equal(h.state.machine, machine, "still running");
    assert.deepEqual(h.state.card, kept, "with its unsaved bytes");
    assert.equal(h.store.running, "a");
    assert.match(h.emulator.snapshot().problem, refusal);
    assert.match(h.emulator.snapshot().saveFailure, /quota exceeded/, "the save's warning stays");
  }
  fail = false;
  await h.autosave();
  assert.equal(h.emulator.snapshot().problem, null, "a save clears the refusal");
  assert.ok(fs(h.store.saves.at(-1).image).find("MINE.TXT"), "the change is in the library");
  await h.emulator.insert("b");
  assert.equal(h.state.run.id, "b", "and the card can go");
  await h.emulator.powerOff();
  assert.equal(h.emulator.snapshot().card, null);
  assert.equal(h.emulator.snapshot().problem, null, "a saved card powers off with nothing to say");
});

test("a card that can never be saved can be exported, kept in, or let go: Discard unsaved changes makes the refused Change card or Power off without its changes", async () => {
  const h = await running({
    save: async () => {
      throw new Error("storage is broken");
    },
  });
  fs(h.state.card).write("MINE.TXT", Uint8Array.of(65));
  h.persistence.dirty();
  await h.autosave();

  await h.emulator.insert("b");
  assert.equal(h.state.run.id, "a", "refused");
  assert.match(h.emulator.snapshot().refused, /^Card a isn't saved in this browser \(storage is broken\)/, "the page asks");
  // Export takes the bytes the library doesn't have.
  assert.ok(fs(h.store.runningImage()).find("MINE.TXT"));
  h.emulator.keepCard();
  assert.equal(h.emulator.snapshot().refused, null, "kept in: the page stops asking");
  assert.match(h.emulator.snapshot().problem, /^Card a isn't saved/, "and still says why");
  await h.emulator.discardUnsaved();
  assert.equal(h.state.run.id, "a", "a kept card isn't discarded later");

  await h.emulator.insert("b");
  assert.ok(h.emulator.snapshot().refused, "asked again");
  await h.emulator.discardUnsaved();
  assert.equal(h.state.run.id, "b", "Change card went ahead");
  assert.equal(h.store.running, "b");
  assert.match(h.state.serialText, /\[power off: unsaved changes discarded\]/);
  assert.equal(h.emulator.snapshot().refused, null);
  assert.equal(h.emulator.snapshot().problem, null);
  assert.ok(!h.store.saves.some((save) => fs(save.image).find("MINE.TXT")), "the change is lost, as the page said");

  fs(h.state.card).write("MORE.TXT", Uint8Array.of(66));
  h.persistence.dirty();
  await h.emulator.powerOff();
  assert.equal(h.state.run.id, "b", "Power off refused");
  await h.emulator.discardUnsaved();
  assert.equal(h.emulator.snapshot().card, null, "and made without the changes");
  assert.equal(h.store.running, null);
});

test("an upload that fails before it changes the card doesn't keep the card in: the library holds every byte the machine has", async () => {
  let fail = false;
  const h = await running({
    save: async () => {
      if (fail) throw new Error("quota exceeded");
    },
  });
  fail = true;
  await assert.rejects(h.emulator.editCard(withFile("BIG.DAT")), /quota exceeded/);
  assert.ok(!fs(h.state.card).find("BIG.DAT"), "the card is as it was");
  await h.emulator.powerOff();
  assert.equal(h.emulator.snapshot().card, null, "powered off");
  assert.equal(h.emulator.snapshot().refused, null);
  assert.equal(h.emulator.snapshot().problem, null);
  assert.match(h.state.serialText, /\[power off\]/);
});

test("the card used last is chosen outside the lifecycle turns: while a first visit's starter card downloads, a card asked for goes in, and the late choice gives way", async () => {
  const chosen = gate();
  const store = stubLibrary({ a: card(), b: card() });
  store.cardToRun = () => chosen.promise;
  const h = await emulatorHarness({ store });
  const first = h.emulator.insert();
  await tick();
  assert.equal(h.emulator.snapshot().power, "starting", "the page says a card is on its way");
  assert.equal(h.internals.state.lifecyclePending, 0, "nothing waits behind the download");
  await h.emulator.insert("b");
  assert.equal(h.internals.state.run.id, "b", "the card asked for went in");
  chosen.release({ id: "a" });
  await first;
  assert.equal(h.internals.state.run.id, "b", "the late choice gave way");
  assert.equal(h.emulator.snapshot().power, "on");
});

test("a card used last that can't be chosen says why, when nothing was asked for meanwhile", async () => {
  const store = stubLibrary({ a: card() });
  store.cardToRun = async () => {
    throw new Error("the starter card's files took longer than 15 seconds to download");
  };
  const h = await emulatorHarness({ store });
  await h.emulator.insert();
  assert.equal(h.emulator.snapshot().power, "off");
  assert.equal(h.emulator.snapshot().problem, "The card couldn't be started: the starter card's files took longer than 15 seconds to download");
});

test("a Discard is for the run it was refused for: once another card is in, it does nothing, and only one is made", async () => {
  let fail = true;
  let held = null;
  const h = await running({
    save: async () => {
      if (held) await held.promise;
      if (fail) throw new Error("quota exceeded");
    },
  });
  fs(h.state.card).write("MINE.TXT", Uint8Array.of(65));
  h.persistence.dirty();
  await h.autosave();
  await h.emulator.powerOff();
  assert.ok(h.emulator.snapshot().refused, "Power off on a asks");

  // Run b while a's save is retried, then Discard on a's dialog, twice.
  fail = false;
  held = gate();
  const runB = h.emulator.insert("b");
  await tick();
  const discards = [h.emulator.discardUnsaved(), h.emulator.discardUnsaved()];
  const asking = h.emulator.snapshot().refused;
  held.release();
  held = null;
  await Promise.all([runB, ...discards]);
  assert.ok(fs(h.store.saves.at(-1).image).find("MINE.TXT"), "a's save succeeded");
  assert.equal(h.state.run?.id, "b", "b stays in");
  assert.equal(h.emulator.snapshot().power, "on");
  assert.equal(h.store.running, "b");
  assert.doesNotMatch(h.state.serialText, /discarded/);
  assert.equal(h.emulator.snapshot().problem, null);
  assert.equal(asking, null, "the dialog closed at the first click");
});

test("a Discard clicked after its card has gone closes the dialog and does nothing", async () => {
  let fail = true;
  const h = await running({
    save: async () => {
      if (fail) throw new Error("quota exceeded");
    },
  });
  fs(h.state.card).write("MINE.TXT", Uint8Array.of(65));
  h.persistence.dirty();
  await h.autosave();
  await h.emulator.insert("b");
  assert.ok(h.emulator.snapshot().refused);
  h.emulator.keepCard();
  fail = false;
  await h.autosave();
  await h.emulator.insert("b");
  assert.equal(h.state.run.id, "b");
  // A refusal of a, still shown, whose run has gone: Discard closes it.
  h.state.refused = { message: "Card a isn't saved", run: { id: "a" }, discard: () => assert.fail("not made") };
  await h.emulator.discardUnsaved();
  assert.equal(h.state.refused, null);
  assert.equal(h.state.run.id, "b");
});

test("a guest write of the bytes already there doesn't keep the card in when storage refuses it", async () => {
  let fail = false;
  const h = await running({
    save: async () => {
      if (fail) throw new Error("quota exceeded");
    },
  });
  fail = true;
  h.state.card[0] = h.state.card[0];
  h.persistence.dirty();
  await h.autosave();
  assert.equal(h.emulator.snapshot().saving, "Not saved", "the write failed");
  await h.emulator.powerOff();
  assert.equal(h.emulator.snapshot().card, null, "powered off");
  assert.equal(h.emulator.snapshot().refused, null);
  assert.match(h.state.serialText, /\[power off\]/);
  assert.doesNotMatch(h.state.serialText, /discarded/);
});

test("a card put in and powered off while the card used last is still being chosen leaves the emulator idle at once", async () => {
  const chosen = gate();
  const store = stubLibrary({ a: card(), b: card() });
  store.cardToRun = () => chosen.promise;
  const h = await emulatorHarness({ store });
  const first = h.emulator.insert();
  await h.emulator.insert("b");
  await h.emulator.powerOff();
  assert.equal(h.emulator.snapshot().power, "off", "idle, so the page offers the card used last");
  assert.equal(h.emulator.snapshot().card, null);
  chosen.release({ id: "a" });
  await first;
  assert.equal(h.emulator.snapshot().power, "off", "the late choice gave way");
});

test("a change made during an autosave is saved after it, so the library ends with the change", async () => {
  const held = gate();
  const h = await running({
    save: async () => {
      if (!h.store.saves.length) await held.promise;
    },
  });
  h.persistence.dirty();
  const timer = h.autosave();
  await tick();
  const changed = h.emulator.editCard(withFile("COPIED.TXT"));
  const queued = h.autosave();
  await tick();
  assert.equal(h.store.saves.length, 0);
  held.release();
  await Promise.all([timer, changed, queued]);
  assert.ok(!fs(h.store.saves[0].image).find("COPIED.TXT"), "the autosave's own bytes first");
  assert.ok(fs(h.store.saves.at(-1).image).find("COPIED.TXT"), "then the change");
});
