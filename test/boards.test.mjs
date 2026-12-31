// Boot the page card on serial,
// VDP, GLCD and dual-display boards.
// Test VDP widths 80, 40 and 32.
// A serial board at 40 must omit width
// errors from startup.
// With no card, require the reason on serial and no A>.
// Emulator checks. Run npm run tecos
// before these tests.

import { test } from "node:test";
import assert from "node:assert/strict";
import { BOARDS, Machine, TEST_CLOCK, card, power, rom } from "./lib/page.mjs";

const BOOT = 300_000_000; // Boot and startup cycle limit.

/** Read the selected console as rows. */
function rows(m, board) {
  if (BOARDS[board].tms) return m.screen().map((l) => l.trimEnd());
  if (BOARDS[board].matrix) return m.glcdScreen().map((l) => l.trimEnd());
  return m.serialText().split(/\r?\n/).map((l) => l.trimEnd());
}

/**
 * Boot the page card at the chosen width.
 * Wait for startup to finish at A>.
 */
async function boot(board, width = 80) {
  const m = power(await card(), board, width);
  m.runUntilChecked(() => m.ready() && rows(m, board).some((l) => /^A:WORK>$/.test(l)), BOOT, `${board} at ${width}: the prompt`);
  return m;
}

const CASES = [
  ["serial", 80],
  ["serial", 40],
  ["vdp", 80],
  ["vdp", 40],
  ["vdp", 32],
  ["glcd", 80],
  ["both", 80],
];

for (const [board, width] of CASES) {
  const name = { serial: "the serial board", vdp: "the VDP board", glcd: "the GLCD board", both: "the board with both displays" }[board];
  test(`the page's card reaches A> on ${name} at ${width}`, { timeout: 120_000 }, async () => {
    const m = await boot(board, width);
    if (BOARDS[board].tms) assert.equal(m.read(m.sym("VWID")), width, "the console's width");
    if (board === "serial") assert.doesNotMatch(m.text(0), /\d\d\?/, "nothing said of the width at boot");
    assert.deepEqual(m.violations, []);
  });
}

test("with no card the serial board says no volume is mounted, offers R retry> and gives no prompt", { timeout: 120_000 }, () => {
  const m = new Machine({ ...rom(), sdImage: undefined, glcd: false, clock: TEST_CLOCK });
  m.expect(/R retry> $/, { from: 0, maxCycles: BOOT });
  assert.match(m.text(0), /No volume mounted, error \w+/, "the reason on serial");
  assert.doesNotMatch(m.text(0), /A(:\w*)?>/, "no prompt");
});

test("LIVE creates and reopens a project while VDP frame interrupts are masked", async () => {
  const image = await card();
  for (const create of [true, false]) {
    const m = power(image, "vdp", 32);
    m.runUntilChecked(() => m.ready(), BOOT, "shell");
    const wait = re => {
      m.runUntilChecked(() => re.test(m.lcdScreen().join("|")), 200e6, String(re));
      const settled = m.cycles + 350000;
      m.runUntil(() => m.cycles >= settled, 400000);
    };
    const key = (code, fn = false) => {
      for (const down of [true, false]) {
        if (fn) m.tec1g.applyMatrixKey(0, 2, down);
        m.tec1g.applyMatrixKey(code >> 3, code & 7, down);
        const end = m.cycles + (down ? 150000 : 800000);
        m.runUntil(() => m.cycles >= end, 900000);
      }
    };
    m.typeMatrix("live greet\r");
    if (create) {
      wait(/Create project\?Enter/);
      key(10);
    }
    wait(/0100>RET.*DEBUG/);
    assert.equal(m.cpu.state.iff1, false);
    // Enable vertical blank through the board port while LIVE has DI.
    m.bus.ioWrite(0xbf, m.vdp.registers[1] | 32);
    m.bus.ioWrite(0xbf, 0x81);
    m.bus.ioRead(0xbf);
    const frame = m.cycles + 80000;
    m.runUntil(() => m.cycles >= frame, 80100);
    assert.equal(m.vdp.intAsserted, true);
    key(20, true);
    wait(/HELP 1\//);
    key(12);
    // Help closes onto the instruction. The initial DEBUG hint has expired.
    wait(/0100>RET/);
    assert.equal(m.bus.ioRead(0xbf) & 128, 128);
    m.bus.ioWrite(0xbf, m.vdp.registers[1] & ~32);
    m.bus.ioWrite(0xbf, 0x81);
    key(19, true);
    wait(/Quit LIVE/);
    key(10);
    m.runUntilChecked(() => m.ready(), BOOT, "return to shell");
    assert.deepEqual(m.violations, []);
  }
});
