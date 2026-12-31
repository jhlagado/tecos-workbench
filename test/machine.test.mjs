import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Machine } from './lib/machine.mjs';

function board(tms) {
  const rom = new Uint8Array(16384);
  // DI, SP=9000h, IM 1, R1=E2h, EI, HALT, INC C, HALT.
  rom.set([
    0xf3, 0x31, 0, 0x90, 0xed, 0x56, 0x3e, 0xe2, 0xd3, 0xbf, 0x3e, 0x81, 0xd3, 0xbf, 0xfb, 0x76, 0x0c, 0x76,
  ]);
  rom.set([0xdb, 0xbf, 0xfb, 0xed, 0x4d], 0x38);
  return new Machine({ rom, symbols: new Map(), tms });
}

test('a VDP frame wakes HALT through IM 1, then IN (BFh) releases INT', () => {
  const m = board(true);
  const fcb = new TextEncoder().encode(' GAME    ASM');
  m.bus.memory.set(fcb, 0x5c);
  m.runUntil(() => m.cycles >= 80000, 80100);
  assert.equal(m.pc, 16);
  assert.equal(m.cpu.state.halted, true);
  assert.equal(m.vdp.intAsserted, true);
  assert.equal(m.step().cycles, 13);
  assert.equal(m.pc, 0x38);
  assert.equal(m.vdp.intAsserted, true);
  m.step();
  assert.equal(m.cpu.state.a & 128, 128);
  assert.equal(m.vdp.intAsserted, false);
  m.runUntil(() => m.pc === 17, 40);
  assert.equal(m.cpu.state.c, 1);
  assert.equal(m.cpu.state.sp, 0x9000);
  assert.deepEqual(m.bus.memory.slice(0x5c, 0x68), fcb);
  m.reset();
  assert.equal(m.pc, 0);
  assert.equal(m.vdp.registers[1], 0);
});

test('without the VDP an enabled HALT remains idle across frame boundaries', () => {
  const m = board(false);
  m.runUntil(() => m.cycles >= 160000, 160100);
  assert.equal(m.pc, 16);
  assert.equal(m.cpu.state.halted, true);
  assert.equal(m.bus.ioRead(0xbf), 0xff);
});

test('console output is observed only when the interrupted instruction executes', () => {
  const m = board(true);
  m.conout = 16;
  m.runUntil(() => m.cycles >= 80000, 80100);
  assert.deepEqual(m.output, []);
  m.cpu.state.halted = false;
  assert.equal(m.executingInstruction, false);
  m.step();
  assert.deepEqual(m.output, []);
  m.runUntil(() => m.pc === 17, 80);
  assert.deepEqual(m.output, [0]);
});

test('the board clock advances written time and honours the clock halt bit', () => {
  const m = new Machine({
    rom: new Uint8Array(16384),
    symbols: new Map(),
    clock: new Date(2026, 0, 1, 0, 0, 58),
  });
  m.rtc.refreshTimeRegisters();
  assert.equal(m.rtc.readRegister(0), 0x58);
  m.rtc.writeRegister(0, 0x59);
  m.cycles += 4000000;
  m.rtc.refreshTimeRegisters();
  assert.equal(m.rtc.readRegister(0), 0);
  assert.equal(m.rtc.readRegister(1), 1);
  m.rtc.writeRegister(0, 0x89);
  m.cycles += 8000000;
  m.rtc.refreshTimeRegisters();
  assert.equal(m.rtc.readRegister(0), 0x89);
});
