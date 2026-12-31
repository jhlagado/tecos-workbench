// Actual CPU traces at the pinned firmware. Fixtures are installed on an
// owned card before boot; explicit command input drives normal steps only.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { Machine, symbolsFromD8 } from '../../tec-os/host/machine.mjs';
import { fontBytes } from '../../tec-os/tools/lib/font.mjs';
import { prepareCard } from '../../tec-os/host/card.mjs';
import { createContainer, parseContainer, findVolume, volumePayload } from '../../tec-os/tools/lib/container.mjs';
import { CpmVolume } from '../../tec-os/tools/lib/cpmfs.mjs';
import { bindGuestProfile, GuestCacheObserver } from '../../src/guest-cache.mjs';
import { checkGuestProfile } from '../../tools/guest-profile.mjs';
import { ROOT } from './root.mjs';
import pins from '../../pins.json' with { type: 'json' };
const shell = readFileSync(new URL('../../tec-os/dist/files/SHELL.COM', import.meta.url));
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const rom = new Uint8Array(readFileSync(new URL('../../tec-os/dist/tecos.rom', import.meta.url)));
const symbols = symbolsFromD8(JSON.parse(readFileSync(new URL('../../tec-os/dist/tecos.d8.json', import.meta.url))));
const s = Object.fromEntries(symbols);
const memoryProfile = { ram96: false, windowRam: true, mains: 2, expands: 2 };
const binding = await bindGuestProfile(rom, symbols);
const LIMIT = 50_000_000;
// The pinned SHELL.COM, loaded at 0100h: its stack top, set by the LD SP,nn
// after the size check, and its one line read, LD (SH_HIST),A / LD DE,SH_BUF /
// LD C,10 / JP 5. The prompt reaches it by LD A,FFh / CALL, so the BDOS
// returns straight to the prompt.
const shellInput = (() => {
  assert.equal(shell[0x0b], 0x31, 'LD SP,STKTOP');
  const only = (bytes, what) => {
    const at = shell.indexOf(Buffer.from(bytes));
    assert.ok(at >= 0 && shell.indexOf(Buffer.from(bytes), at + 1) < 0, what);
    return at;
  };
  const read = only([0x0e, 10, 0xc3, 5, 0], 'one BDOS 10 jump');
  assert.equal(shell.indexOf(Buffer.from([0x0e, 10, 0xcd, 5, 0])), -1, 'no other BDOS 10 call');
  assert.equal(shell[read - 3], 0x11, 'LD DE,SH_BUF');
  assert.equal(shell[read - 6], 0x32, 'LD (SH_HIST),A');
  const entry = 0x100 + read - 6;
  const prompt = only([0x3e, 0xff, 0xcd, entry & 255, entry >> 8], 'one prompt call');
  return { sp: shell.readUInt16LE(0x0c), buffer: shell.readUInt16LE(read - 2), back: 0x105 + prompt };
})();

function program({ hardware = false, bios = false } = {}) {
  const code = [], addresses = [];
  const de = target => { code.push(0x11, 0, 0); addresses.push([code.length - 2, target]); };
  const bdos = fn => code.push(0x0e, fn, 0xcd, 5, 0);
  de('fcb'); bdos(22); de('data'); bdos(26); de('fcb'); bdos(21);
  const afterWrite = 0x100 + code.length;
  if (hardware) code.push(0x0e, 0, 0xcd, s.TEC_SVC & 255, s.TEC_SVC >> 8);
  const afterHardware = 0x100 + code.length;
  if (bios) code.push(0xcd, (s.RAMBIOS + 6) & 255, (s.RAMBIOS + 6) >> 8);
  const spin = 0x100 + code.length; code.push(0xc3, spin & 255, spin >> 8);
  const fcb = 0x100 + code.length, data = fcb + 36;
  for (const [at, target] of addresses) { const value = target === 'fcb' ? fcb : data; code[at] = value & 255; code[at + 1] = value >> 8; }
  code.push(0, ...new TextEncoder().encode('OBSPEND DAT'), ...new Array(24).fill(0), ...new Array(128).fill(0x5a));
  assert.equal(code.length + 0x100, data + 128);
  return { bytes: Uint8Array.from(code), fcb, data, afterWrite, afterHardware, spin };
}

// The shell fills the STARTUP.CMD drive from SH_SYS before input.
const loadedShell = Buffer.from(shell);
const startupDrive = shell.indexOf('\0STARTUP CMD');
assert.ok(startupDrive >= 0);
loadedShell[startupDrive] = 3; // SYSTEM is C: on the starter card.

function ordinaryInput(f) {
  const m = f.m, memory = m.cpu.hardware.memory;
  const route = memory[s.CONMOD] & 1 ? 'matrix' : 'serial';
  if (m.pc !== s[route === 'matrix' ? 'CINMX' : 'CINLP'] || !m.classicBankIn || memory[s.HKDEP] !== 1 || memory[s.HKBUSY] || memory[s.STPOS] < 0x80) return null;
  const word = at => Number.isInteger(at) && at >= 0 && at < 0xffff ? memory[at] | memory[at + 1] << 8 : undefined;
  const sp = word(s.OLDSP), back = word(sp), buffer = m.lineBuf;
  let kind;
  if (sp === s.CSTKTOP - 2 && buffer === s.CMDBUF &&
      [0x0e, 10, 0xcd, 5, 0].every((byte, i) => memory[back - 5 + i] === byte)) kind = 'bare command input';
  // SHELL.COM at 0100h sets its own SP and enters BDOS 10 with DE=SH_BUF.
  // Check the entire loaded program, the return site and both operands.
  // STPOS: startup tried and the shell selected. HFLAG: a prompt's line.
  if ((memory[s.STPOS] & 0x81) === 0x81 && memory[s.HFLAG] === 0xff && back === shellInput.back &&
      sp === shellInput.sp - 2 && buffer === shellInput.buffer &&
      loadedShell.equals(memory.subarray(0x100, 0x100 + shell.length))) kind = 'shell command input';
  return kind ? { kind, route, sp, back, buffer, pc: m.pc, cycles: m.cycles } : null;
}

function nestedLayoutCard(image) {
  const source = parseContainer(image);
  const result = createContainer(source.volumes.map(v => ({ geometry: v.g.name, label: v.label,
    mount: v.drive ?? '-', readOnly: v.readOnly })), { drives: 3 });
  const target = parseContainer(result);
  for (let i = 0; i < source.volumes.length; i++) volumePayload(result, target.volumes[i]).set(volumePayload(image, source.volumes[i]));
  assert.equal(target.volumes.find(v => v.label === 'BASIC').drive, null);
  assert.ok(!target.volumes.some(v => v.drive === 'D')); return result;
}

function puritySnapshot(m) {
  const sd = Object.fromEntries(Object.entries(m.sd).filter(([key, value]) => key !== 'image' && typeof value !== 'function'));
  return { memory: m.cpu.hardware.memory.slice(), banks: m.banks.map(bank => bank.slice()),
    cpu: Object.fromEntries(Object.entries(m.cpu.cpu).filter(([key]) => key !== 'hardware').map(([key, value]) => {
      assert.ok(typeof value === 'number' || typeof value === 'boolean' || key === 'flags' || key === 'flags_prime', `unexpected CPU snapshot field ${key}`);
      return [key, structuredClone(value)];
    })), cycles: m.cycles, latch: m.sysCtrl,
    card: m.sdImage.slice(), sd: structuredClone(sd) };
}

async function fixture({ board = 'serial', fixtureProgram = null, observe = true, purity = true, bootSteps = null, measureStack = false, cardTransform = null } = {}) {
  checkGuestProfile(); assert.equal(binding.supported, true);
  assert.equal(sha(shell), pins.files['SHELL.COM']);
  Machine.font = fontBytes(`${ROOT}/tec-os`);
  let image = new Uint8Array(readFileSync(new URL('../../tec-os/dist/starter.img', import.meta.url)));
  if (cardTransform) image = cardTransform(image);
  const v = findVolume(parseContainer(image), 'A');
  if (fixtureProgram) new CpmVolume(volumePayload(image, v), v.g).write('OBSPROBE.COM', fixtureProgram.bytes);
  const prepared = prepareCard(image, 'tms', board === 'matrix' ? '40' : '80'); assert.equal(prepared.problem, null);
  // The CRT board has the matrix and so the LCD, which would hold the console;
  // it starts on serial, as its guest then installs a CRT driver of its own.
  // That driver lives in the TPA, so the board keeps the ROM's bare prompt:
  // SHELL.COM, loaded at warm boot, would overwrite it.
  if (board === 'crt') {
    const a = findVolume(parseContainer(image), 'SYSTEM'), fs = new CpmVolume(volumePayload(image, a), a.g);
    const startup = Buffer.from(fs.read('STARTUP.CMD')).toString('latin1').split('\x1a')[0];
    assert.match(startup, /^CON VDP 80\r$/m); assert.match(startup, /^SHELL\.COM\r\n/m);
    const lines = startup.replace(/^CON VDP 80\r$/m, 'CON TTY\r').replace(/^SHELL\.COM\r\n/m, '');
    fs.write('STARTUP.CMD', Buffer.from(`${lines}\x1a`, 'latin1'));
  }
  const bootVolume = findVolume(parseContainer(image), 'SYSTEM');
  const actualShell = new CpmVolume(volumePayload(image, bootVolume), bootVolume.g).read('SHELL.COM');
  const records = Buffer.alloc(Math.ceil(shell.length / 128) * 128);
  shell.copy(records);
  assert.ok(records.equals(actualShell), 'the pinned shell including record padding');
  const m = new Machine({ rom, symbols, sdImage: image, ...memoryProfile,
    tms: board === 'matrix', matrix: board === 'matrix' || board === 'crt', glcd: false, clock: new Date('2026-01-01T12:00:00Z') });
  const observer = new GuestCacheObserver(m, binding, memoryProfile, image);
  assert.equal(observer.status().supported, true);
  const observations = []; let steps = 0, purityChecks = 0, workerLowest = s.HKSTKT, maxDepth = 0, workerSamples = 0, callbackEntries = 0, nestedEntries = [];
  const step = () => {
    if (measureStack && m.classicBankIn) {
      const memory = m.cpu.hardware.memory, depth = memory[s.HKDEP], busy = memory[s.HKBUSY];
      if (m.pc === s.BENTRY && depth > 0) nestedEntries.push({ pc: m.pc, cycles: m.cycles, fn: m.cpu.cpu.c, depth, busy,
        apiReturn: memory[s.APIRTPC] | memory[s.APIRTPC + 1] << 8 });
      if (fixtureProgram?.hook === m.pc && busy) callbackEntries++;
    }
    const pre = observe ? observer.beforeStep() : null;
    const prePC = m.pc; m.step(); steps++;
    if (measureStack && m.classicBankIn) {
      maxDepth = Math.max(maxDepth, m.cpu.hardware.memory[s.HKDEP]);
      const sp = m.cpu.cpu.sp;
      if (m.cpu.hardware.memory[s.HKBUSY] && sp > s.STKTOP && sp <= s.HKSTKT) { workerLowest = Math.min(workerLowest, sp); workerSamples++; }
    }
    const eligible = [s.RETWORD + 9, s.HKAPIRET + 8].includes(prePC) ||
      [s.CINLP, s.CINMX, s.HKNOTICE, s.HKNOTICE - 17].includes(m.pc);
    const before = observe && purity && eligible ? puritySnapshot(m) : null;
    if (observe) observer.afterStep(pre);
    if (before) { assert.deepEqual(puritySnapshot(m), before); purityChecks++; }
    const status = observer.status();
    if (status.current) observations.push({ ...status.sample, a: m.cpu.cpu.a, observedError: status.error, ambiguousError: status.ambiguousError, resolvedPending: status.resolvedPending, prePC, sp: m.cpu.cpu.sp, depth: m.cpu.hardware.memory[s.HKDEP], busy: m.cpu.hardware.memory[s.HKBUSY] });
  };
  const run = (done, why) => {
    const end = m.cycles + LIMIT;
    while (!done()) {
      if (m.cycles >= end) throw Error(`${why}: cycle ceiling at ${m.pc.toString(16)}; ${JSON.stringify(observer.status())}`);
      m.pumpInput(); step();
    }
  };
  const probe = { m };
  try {
    if (observe) run(() => ordinaryInput(probe) !== null, 'explicit boot to first owned ordinary input');
    else { assert.ok(Number.isInteger(bootSteps) && bootSteps > 0); for (let i = 0; i < bootSteps; i++) { m.pumpInput(); step(); } }
  } catch (error) {
    console.log(JSON.stringify({ case: 'fixture-boot-failure', board, pc: m.pc, sp: m.cpu.cpu.sp, cycles: m.cycles,
      card: sha(image), status: observer.status(), observations: observations.slice(-10),
      fixture: fixtureProgram ? { sha256: sha(fixtureProgram.bytes), bytesHex: Buffer.from(fixtureProgram.bytes).toString('hex'),
        labels: Object.fromEntries(Object.entries(fixtureProgram).filter(([name]) => name !== 'bytes')) } : null }));
    throw error;
  }
  const bootCount = steps;
  return { m, observer, image, fixtureProgram, observations, step, run, bootSteps: bootCount, get steps() { return steps; }, get purityChecks() { return purityChecks; }, get workerLowest() { return workerLowest; }, get maxDepth() { return maxDepth; }, get workerSamples() { return workerSamples; },
    get callbackEntries() { return callbackEntries; }, get nestedEntries() { return nestedEntries; },
    resetTracking() { workerLowest = s.HKSTKT; maxDepth = workerSamples = callbackEntries = 0; nestedEntries = []; } };
}


export { sha, s, memoryProfile, program, puritySnapshot, ordinaryInput, nestedLayoutCard, fixture };
