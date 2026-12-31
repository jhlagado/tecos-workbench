// Workbench TEC-1G. The CPU executes one instruction per board step.
import { createBoard } from './board.mjs';
import { Z80 } from './z80/cpu.ts';
import { createTec1gMemoryHooks } from './tec1g-memory.mjs';
import { SdSpi } from './sd-spi.mjs';
import { getMatrixCombosForAscii } from './matrix-keymap.mjs';
import { Ds1302 } from './ds1302.mjs';
function toLatin1(bytes) {
  let text = '';
  for (const byte of bytes) text += String.fromCharCode(byte);
  return text;
}

// A RAM scanner can poll the matrix again
// after acknowledging a key. Keep arrows
// down for fifty milliseconds there. The
// ROM console consumes the key directly.
const ARROW_HOLD_CYCLES = 200_000;

const MODIFIER_KEY = { shift: 0, ctrl: 1, fn: 2 };

/**
 * The matrix key, and its modifier, that types CODE as Tecos reads the
 * matrix, with no Caps Lock or Alt. The runtime's table gives 01h-07h first
 * as keys 1-7, the key of that number. 03h-06h stay the arrow keys 3-6, which
 * the tests and the Viewer type that way; Ctrl with C to F goes through
 * enqueueKey. But keys 1, 2 and 7 are Ctrl, Fn and Caps Lock, which type
 * nothing, so 01h, 02h and 07h are typed as Ctrl with A, B and G, as on the
 * board: 07h never toggles Caps Lock.
 */
const CTRL_LETTER = new Set([0x01, 0x02, 0x07]);
function matrixCombo(code) {
  const combos = getMatrixCombosForAscii(code).filter((c) => !c.capsLock && c.modifier !== 'alt');
  return (CTRL_LETTER.has(code) && combos.find((c) => c.modifier === 'ctrl' && c.row > 0)) || combos[0];
}

const SD_PORT = 0xfd;
const RTC_PORT = 0xfc;

/** Symbol map (name to address) from a D8 debug map object. */
export function symbolsFromD8(d8) {
  const map = new Map();
  for (const s of d8.symbols) map.set(s.name.toUpperCase(), s.address ?? s.value);
  return map;
}

export class Machine {
  /**
   * clock: the DS1302's time. Left out, it is the host's time, as on a board
   * whose clock was set; a Date starts the clock there and advances it with
   * the emulated cycles at 4 MHz, so a run reads the same time on any host.
   */
  /*
   * glcd: true for a machine with the ST7920 GLCD, which GLCD.SVC drives;
   * false, the default, for one without: its busy flag never clears. The
   * ROM's console is the 20 x 4 LCD (KD-488), so the GLCD is an add-on that
   * only a loaded GLCD.SVC uses; a board with both displays is { tms: true,
   * glcd: true, matrix: true }.
   * ram96: decode the system latch as the TEC-1G documentation's 96K scheme
   * instead of the runtime's bank field (latch bits 3-6): bit 3 (MAIN) picks MAIN 0 or
   * MAIN 1, 32 KiB each, at 0000h-7FFFh, and bit 2 (EXPAND) EXPAND 0 or
   * EXPAND 1, 16 KiB each, at 8000h-BFFFh. mains: 1 when MAIN 1 is not
   * fitted, so bit 3 changes nothing; expands: 1 when EXPAND 1 is not (a
   * 16 KiB U9), so bit 2 changes nothing. ROM, the boot overlay and PROTECT
   * (4000h-7FFFh) behave as before.
   */
  constructor({
    rom,
    symbols,
    sdImage,
    highCapacity = true,
    ramFill = 0x00,
    tms = false,
    matrix = false,
    glcd = false,
    windowRam = true,
    rtc = true,
    clock,
    ram96 = false,
    mains = 2,
    expands = 2,
    onSdWrite,
  }) {
    this.symbols = symbols;
    // output: every byte the BIOS was asked to put on the console, whichever
    // device is in use. serial: the bytes that left the serial port.
    this.output = [];
    this.outputText = ''; // output decoded, extended as text() is asked for more
    this.serial = [];
    this.violations = [];
    this.cycles = 0;
    this.sdImage = sdImage;
    this.sd = sdImage
      ? new SdSpi({ image: sdImage, highCapacity, ...(onSdWrite ? { onWrite: onSdWrite } : {}) })
      : null;
    this.tec1g = createBoard(matrix, tms, (byte) => this.serial.push(byte));
    this.vdp = this.tec1g.state.display.tms9918;
    const start = clock?.getTime();
    const hz = this.tec1g.state.timing.clockHz;
    const now = clock ? () => start + Math.floor((this.cycles * 1000) / hz) : Date.now;
    this.rtc = rtc ? new Ds1302(now) : null;
    const base = this.tec1g.ioHandlers;
    const io = {
      read: (port) => {
        const p = port & 0xff;
        if (p === 0xfe) this.lastMatrixScan = this.cycles;
        if (p === SD_PORT) return this.sd ? this.sd.read() : 0xff;
        if (p === RTC_PORT) return this.rtc ? this.rtc.read() : 0xff;
        if (!glcd && (p === 0x07 || p === 0x87)) return 0xff;
        return base.read(port);
      },
      write: (port, value) => {
        if ((port & 0xff) === SD_PORT) {
          if (this.sd) this.sd.write(value);
          return;
        }
        if ((port & 0xff) === RTC_PORT) {
          if (this.rtc) this.rtc.write(value & 0xff);
          return;
        }
        base.write(port, value);
      },
    };
    const memory = new Uint8Array(0x10000).fill(ramFill);
    memory.set(rom, 0xc000);
    const hardware = { memory, ioRead: io.read, ioWrite: io.write };
    this.bus = hardware;
    this.cpu = new Z80(hardware);
    const hooks = createTec1gMemoryHooks(this.bus.memory, this.tec1g.state.system);
    this.banks = hooks.expandBanks;
    for (const bank of this.banks) bank.fill(ramFill);
    const system = this.tec1g.state.system;
    // windowRam false models a board with nothing at 8000h-BFFFh: reads
    // float high and writes go nowhere.
    const empty = (a) => !windowRam && a >= 0x8000 && a < 0xc000;
    let ram = hooks;
    // Bit 2 of the latch maps another bank at 8000h-BFFFh, unless ram96 has
    // no EXPAND 1 for it to map.
    this.classicOnly = ram96 && expands < 2;
    if (ram96) {
      this.main = Array.from({ length: mains }, () => new Uint8Array(0x8000).fill(ramFill));
      this.expand = Array.from({ length: expands }, () => new Uint8Array(0x4000).fill(ramFill));
      const main = () => this.main[system.sysCtrl & 0x08 ? mains - 1 : 0];
      const expand = () => this.expand[system.sysCtrl & 0x04 ? expands - 1 : 0];
      ram = {
        memRead: (addr) => {
          const a = addr & 0xffff;
          if (a >= 0xc000 || (system.shadowEnabled && a < 0x0800)) return hooks.memRead(a);
          return a < 0x8000 ? main()[a] : expand()[a - 0x8000];
        },
        memWrite: (addr, value) => {
          const a = addr & 0xffff;
          if (a >= 0xc000) return hooks.memWrite(a, value);
          if (a < 0x8000) {
            if (!(system.protectEnabled && a >= 0x4000)) main()[a] = value & 0xff;
          } else expand()[a - 0x8000] = value & 0xff;
        },
      };
    }
    this.bus.memRead = (addr) => (empty(addr & 0xffff) ? 0xff : ram.memRead(addr));
    const kblast = symbols.get('KBLAST');
    this.bus.memWrite = (addr, value) => {
      const a = addr & 0xffff;
      if (a >= 0xc000) this.violations.push({ kind: 'rom-write', addr: a, pc: this.cpu.state.pc });
      else if (a < 0x0800 && system.shadowEnabled) {
        this.violations.push({ kind: 'overlay-write', addr: a, pc: this.cpu.state.pc });
      }
      if (!empty(a)) {
        ram.memWrite(a, value);
        if (a === kblast && this.classicBankIn) {
          const head = this.pending?.[0];
          if (
            head?.via === 'matrix' &&
            head.down &&
            !head.up &&
            head.key >= 3 &&
            head.key <= 6 &&
            (value & 255) === head.key &&
            head.releaseAt === undefined
          ) {
            const direct = (this.cpu.state.pc & 0xffff) < 0xc000;
            head.releaseAt = this.cycles + (direct ? ARROW_HOLD_CYCLES : 0);
          }
        }
      }
    };
    this.conout = symbols.get('BCONOUT');
    // The buffer of the BDOS 10 line input in progress, -1 for none: set at
    // FNLINE's entry, cleared at the line's end (LINEND, or LINDONE in a ROM
    // from before the editor) and at warm boot's CPMINIT (^C on an empty line
    // warm boots from inside the input).
    this.lineBuf = -1;
    this.lineAt = symbols.get('FNLINE');
    this.lineEnds = [symbols.get('LINEND') ?? symbols.get('LINDONE'), symbols.get('CPMINIT')];
    this.read = (addr) => ram.memRead(addr & 0xffff);
    this.write = (addr, value) => ram.memWrite(addr & 0xffff, value & 0xff);
  }

  sym(name) {
    const value = this.symbols.get(name.toUpperCase());
    if (typeof value !== 'number') throw new Error(`no symbol ${name}`);
    return value;
  }

  get pc() {
    return this.cpu.state.pc & 0xffff;
  }

  get sysCtrl() {
    return this.tec1g.state.system.sysCtrl & 0xff;
  }

  /** True while 8000h-BFFFh holds the classic bank, Tecos's own RAM. */
  get classicBankIn() {
    return this.classicOnly || (this.sysCtrl & 0x04) === 0;
  }

  get physicalBank() {
    const s = this.tec1g.state.system;
    return s.expandEnabled ? s.memoryExpansionPhysicalBank : -1;
  }

  // Interrupt acknowledgement and HALT cycles do not fetch the instruction at PC.
  get executingInstruction() {
    return !this.cpu.state.halted && !(this.vdp.intAsserted && this.cpu.acceptsInterrupt);
  }

  step() {
    const pc = this.executingInstruction ? this.cpu.state.pc : -1;
    if (pc === this.conout) this.output.push(this.cpu.state.c);
    else if (pc === this.lineAt) this.lineBuf = (this.cpu.state.d << 8) | this.cpu.state.e;
    else if (pc === this.lineEnds[0] || pc === this.lineEnds[1]) this.lineBuf = -1;
    const cycles = this.cpu.step(this.vdp.intAsserted);
    this.tec1g.recordCycles(cycles);
    this.cycles += cycles;
    return { cycles, halted: this.cpu.state.halted && !this.cpu.state.iff1 };
  }

  /** Run until predicate() is true; throws after maxCycles. */
  runUntil(predicate, maxCycles = 50_000_000, what = 'condition') {
    const limit = this.cycles + maxCycles;
    while (!predicate()) {
      const r = this.step();
      if (r.halted && !predicate()) throw new Error(`CPU halted at ${this.pc.toString(16)} before ${what}`);
      if (this.cycles > limit) {
        throw new Error(
          `no ${what} within ${maxCycles} cycles; pc=${this.pc.toString(16)}; output:\n${this.text()}`,
        );
      }
    }
  }

  /** Run until predicate() holds, checking it every `every` cycles. For
   *  predicates too costly to test after each instruction, such as reading a
   *  screen. */
  runUntilChecked(predicate, maxCycles = 400_000_000, what = 'condition', every = 20_000) {
    const limit = this.cycles + maxCycles;
    while (!predicate()) {
      const next = this.cycles + every;
      this.runUntil(() => this.cycles >= next, every + 1_000_000, what); // LDIR of a few KiB is one step
      if (this.cycles > limit) {
        throw new Error(`no ${what} within ${maxCycles} cycles; pc=${this.pc.toString(16)}`);
      }
    }
  }

  text(from = 0) {
    const done = this.outputText.length;
    if (done < this.output.length) this.outputText += toLatin1(Uint8Array.from(this.output.slice(done)));
    return this.outputText.slice(from);
  }

  /** Run until the console output since `from` matches pattern. The pattern is
   *  tested again only when the output has grown, not at every instruction. */
  expect(pattern, { from = this.mark ?? 0, maxCycles = 100_000_000 } = {}) {
    let seen = -1;
    this.runUntil(
      () => {
        if (this.output.length === seen) return false;
        seen = this.output.length;
        return pattern.test(this.text(from));
      },
      maxCycles,
      `output ${pattern}`,
    );
    // Output is recorded as the BIOS is asked for it; let the last character
    // reach the screen, normally by running on until the console waits.
    const settle = this.cycles + 2_000_000;
    this.runUntil(() => this.waitingForInput() || this.cycles > settle, 3_000_000, 'console output');
    const out = this.text(from);
    this.mark = this.output.length;
    return out;
  }

  /** True while the console is waiting for, or polling for, a key. */
  waitingForInput() {
    const pc = this.pc;
    this.inputRanges ??= [
      ['CINLP', 'CINWE'],
      ['CSTPOLL', 'CSTGOT'],
      ['CINMX', 'CINME'],
      ['CSTMX', 'CSTMXE'],
      ['KBPOLL', 'KBDELIV'], // scanning the matrix keyboard for a key
    ].map(([a, b]) => [this.sym(a), this.sym(b)]);
    for (const [a, b] of this.inputRanges) if (pc >= a && pc < b) return true;
    return false;
  }

  /**
   * True at a prompt with startup's line taken (its position is 80h or above)
   * and a command line being read: the CCP's own BDOS 10 on CMDBUF, or
   * SHELL.COM's while the history gate HFLAG is FFh.
   */
  ready() {
    const pos = this.symbols.get('STPOS');
    if (pos === undefined) return this.waitingForInput();
    if (!this.waitingForInput() || this.read(pos) < 0x80 || this.lineBuf < 0) return false;
    return this.lineBuf === this.sym('CMDBUF') || this.read(this.sym('HFLAG')) === 0xff;
  }

  /** True while a video display and the matrix keyboard are the console. */
  videoConsole() {
    return (this.read(this.sym('CONMOD')) & 1) === 1;
  }

  /**
   * The display that is the console, from the bits INFO returns in B (CONDEV,
   * ABI 6.6): "lcd", "glcd" or "vdp", or "serial" for the serial terminal.
   */
  consoleDisplay() {
    const b = this.read(this.sym('CONDEV'));
    return b & 0x08 ? 'lcd' : b & 0x04 ? 'glcd' : b & 0x40 ? 'vdp' : 'serial';
  }

  /** The 20 x 4 LCD's four rows as the panel shows them, trailing blanks dropped. */
  lcdScreen() {
    const l = this.tec1g.state.lcdCtrl.lcd;
    return [0, 1, 2, 3].map((r) => String.fromCharCode(...l.slice(r * 20, r * 20 + 20)).trimEnd());
  }

  /**
   * The HD44780's cursor: "blink" for the blinking block, which the pager
   * shows on the LCD console while a page waits for its key, "underline" for
   * the underline alone, the input wait's cursor, or "off"; and the cell it
   * is on, row and column, from the controller's address.
   */
  lcdCursor() {
    const s = this.tec1g.state.lcdCtrl;
    const mode = s.lcdCursorBlink ? 'blink' : s.lcdCursorOn ? 'underline' : 'off';
    const a = s.lcdAddr & 0x7f;
    const row = [0x00, 0x40, 0x14, 0x54].findLastIndex((base) => a >= base && a < base + 20);
    const col = row < 0 ? -1 : a - [0x00, 0x40, 0x14, 0x54][row];
    return { mode, row, col };
  }

  /** True while the ROM's pager waits for a key: at [Press a key], or on the LCD with its blinking block. */
  paging(from = 0) {
    if (!this.waitingForInput()) return false;
    if (/\[Press a key\]$/.test(this.text(from))) return true;
    const display = this.consoleDisplay();
    if (display === 'lcd') return this.lcdCursor().mode === 'blink';
    // The VDP and the GLCD: the page is full and the pause's block is up.
    return (
      display !== 'serial' &&
      this.read(this.sym('PgLine')) >= this.read(this.sym('VHGT')) &&
      this.read(this.sym('VCURV')) === 1
    );
  }

  /** Serial bytes as text. */
  serialText(from = 0) {
    return toLatin1(Uint8Array.from(this.serial.slice(from)));
  }

  /** Type text one character at a time, as a terminal user would: each byte
   *  is sent only when Tecos is waiting and the next waits until it has been
   *  received. */
  type(text, maxCycles = 100_000_000) {
    if (this.videoConsole()) return this.typeMatrix(text, maxCycles);
    const cin = this.sym('CINRX');
    const cst = this.sym('CSTRX');
    for (const ch of text) {
      const code = ch.charCodeAt(0);
      this.runUntil(() => this.waitingForInput(), maxCycles, `input request for ${JSON.stringify(ch)}`);
      this.tec1g.queueSerial([code]);
      this.runUntil(
        () => (this.pc === cin || this.pc === cst) && (this.cpu.state.a & 0x7f) === (code & 0x7f),
        maxCycles,
        `reception of ${JSON.stringify(ch)}`,
      );
    }
  }

  /** Type a command line and wait for the next CCP prompt. */
  command(line, { prompt = /\r\n\d*[A-P](:\S*)?>$/, maxCycles = 400_000_000 } = {}) {
    this.mark = this.output.length;
    this.type(`${line}\r`);
    return this.expect(prompt, { maxCycles });
  }

  /** Name-table address and width of the VDP's current text layout. */
  tmsLayout() {
    const r = this.vdp.registers;
    if (r[0] & 0x04) return { cols: 80, base: (r[2] & 0x0c) << 10 }; // TEXT80, 4 KiB aligned
    if (r[1] & 0x10) return { cols: 40, base: (r[2] & 0x0f) << 10 };
    return { cols: 32, base: (r[2] & 0x0f) << 10 };
  }

  /** The video screen as text rows (reverse-video cells shown plain). */
  screen(cols, rows = 24, base) {
    const layout = this.tmsLayout();
    cols ??= layout.cols;
    base ??= layout.base;
    const vram = this.vdp.vram;
    const lines = [];
    for (let r = 0; r < rows; r += 1) {
      let line = '';
      for (let c = 0; c < cols; c += 1) {
        const v = vram[base + r * cols + c] & 0x7f;
        line += v >= 0x20 && v < 0x7f ? String.fromCharCode(v) : ' ';
      }
      lines.push(line.trimEnd());
    }
    return lines;
  }

  /** The raw name-table byte at row r, column c. */
  cell(r, c) {
    const { cols, base } = this.tmsLayout();
    return this.vdp.vram[base + r * cols + c];
  }

  /**
   * The GLCD console as text: each 6 x 8 cell of the 128 x 64 graphics RAM
   * is matched against the font, 768 bytes from 20h: format/font5x7.txt, which the
   * ROM stores packed and gives out a glyph at a time (TN_GLYPH), and the test
   * library passes the same glyphs in Machine.font. Reverse cells read as
   * their character; unknown patterns read as "?".
   */
  glcdScreen(cols = 21, rows = 8) {
    const gdram = this.tec1g.state.display.glcdCtrl.glcd;
    const { font } = Machine;
    const pixel = (x, y) => (gdram[y * 16 + (x >> 3)] >> (7 - (x & 7))) & 1;
    this.glyphCache ??= new Map();
    const glyphs = this.glyphCache;
    for (let code = glyphs.size ? 0x80 : 0x20; code < 0x80; code += 1) {
      let key = '';
      let rev = '';
      for (let r = 0; r < 8; r += 1) {
        const bits = font[(code - 0x20) * 8 + r];
        for (let px = 0; px < 6; px += 1) {
          const on = (bits >> (7 - px)) & 1;
          key += on;
          rev += on ^ 1;
        }
      }
      if (!glyphs.has(key)) glyphs.set(key, String.fromCharCode(code));
      if (!glyphs.has(rev)) glyphs.set(rev, String.fromCharCode(code));
    }
    const lines = [];
    for (let row = 0; row < rows; row += 1) {
      let line = '';
      for (let col = 0; col < cols; col += 1) {
        let key = '';
        for (let r = 0; r < 8; r += 1)
          for (let px = 0; px < 6; px += 1) key += pixel(col * 6 + px, row * 8 + r);
        line += glyphs.get(key) ?? '?';
      }
      lines.push(line.trimEnd());
    }
    return lines;
  }

  /** Type text on the matrix keyboard: each key goes down until Tecos takes it. */
  typeMatrix(text, maxCycles = 50_000_000) {
    const kblast = this.sym('KBLAST');
    for (const ch of text) {
      const combo = matrixCombo(ch.charCodeAt(0));
      if (!combo) throw new Error(`no matrix key for ${JSON.stringify(ch)}`);
      const key = combo.row * 8 + combo.col;
      const mod = combo.modifier === undefined ? undefined : MODIFIER_KEY[combo.modifier];
      if (mod !== undefined) this.tec1g.applyMatrixKey(0, mod, true);
      this.tec1g.applyMatrixKey(combo.row, combo.col, true);
      this.runUntil(() => this.read(kblast) === key, maxCycles, `matrix key ${JSON.stringify(ch)}`);
      this.tec1g.applyMatrixKey(combo.row, combo.col, false);
      if (mod !== undefined) this.tec1g.applyMatrixKey(0, mod, false);
      this.runUntil(() => this.read(kblast) === 0xff, maxCycles, `release of ${JSON.stringify(ch)}`);
    }
  }

  /**
   * Queue keystrokes for delivery without blocking: call pumpInput() between
   * steps. "serial" sends each byte when Tecos is waiting for one; "matrix"
   * holds each key down until Tecos has seen it, then releases it.
   */
  enqueueInput(text, via = 'serial') {
    this.pending ??= [];
    for (const ch of text) this.pending.push({ code: ch.charCodeAt(0) & 0xff, via });
  }

  /**
   * Queue matrix key KEY (0-63) without blocking, held with modifier key
   * MOD (0 Shift, 1 Ctrl, 2 Fn) when one is given, as pumpInput() delivers
   * a queued character: Fn or Shift with an arrow, which no character names.
   */
  enqueueKey(key, mod) {
    this.pending ??= [];
    this.pending.push({ code: -1, via: 'matrix', key, mod, combo: { row: key >> 3, col: key & 7 } });
  }

  pumpInput() {
    const p = this.pending;
    if (!p || p.length === 0) return;
    const head = p[0];
    if (head.via === 'matrix') {
      const kblast = this.sym('KBLAST');
      if (!head.down) {
        if (!head.combo) {
          const combo = matrixCombo(head.code);
          if (!combo) {
            head.via = 'serial';
            return;
          }
          head.key = combo.row * 8 + combo.col;
          head.combo = combo;
          head.mod = combo.modifier === undefined ? undefined : MODIFIER_KEY[combo.modifier];
        }
        const combo = head.combo;
        if (head.mod !== undefined) this.tec1g.applyMatrixKey(0, head.mod, true);
        this.tec1g.applyMatrixKey(combo.row, combo.col, true);
        head.down = true;
        return;
      }
      // KBLAST is Tecos's byte in the classic bank: while a program has
      // EXPAND 1 in, the byte there is the bank's, so the key stays down.
      if (!this.classicBankIn) return;
      if (!head.up && this.read(kblast) === head.key) {
        if (head.key >= 3 && head.key <= 6) {
          if (head.releaseAt !== undefined && this.cycles < head.releaseAt) return;
        }
        this.tec1g.applyMatrixKey(head.combo.row, head.combo.col, false);
        if (head.mod !== undefined) this.tec1g.applyMatrixKey(0, head.mod, false);
        head.up = true;
        return;
      }
      if (head.up && this.read(kblast) === 0xff) p.shift();
      return;
    }
    if (!head.sent) {
      if (this.waitingForInput()) {
        this.tec1g.queueSerial([head.code]);
        head.sent = true;
      }
      return;
    }
    const pc = this.pc;
    if (
      (pc === this.sym('CINRX') || pc === this.sym('CSTRX')) &&
      (this.cpu.state.a & 0x7f) === (head.code & 0x7f)
    ) {
      p.shift();
    }
  }

  /** The reset button: CPU and latches reset, RAM and the card keep their contents. */
  reset() {
    this.tec1g.resetState();
    this.cpu.reset();
    this.mark = this.output.length;
  }
}
