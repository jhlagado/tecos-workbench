import test from 'node:test';
import assert from 'node:assert/strict';
import { Tms9918 } from '../src/machine/tms9918.mjs';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

// Use the app's TypeScript loader on every supported Node version.
const app = createRequire(new URL('../app/package.json', import.meta.url));
const { runnerImport } = await import(pathToFileURL(app.resolve('vite')));
const entry = fileURLToPath(new URL('../src/machine/z80/cpu.ts', import.meta.url));
const {
  module: { Z80 },
} = await runnerImport(entry, { configFile: false });

function machine(program, ports = {}) {
  const mem = new Uint8Array(65536);
  mem.set(program);
  const cpu = new Z80({
    memRead: (address) => mem[address],
    memWrite(address, value) {
      mem[address] = value;
    },
    ioRead: () => assert.fail('Unexpected IN'),
    ioWrite: () => assert.fail('Unexpected OUT'),
    ...ports,
  });
  Object.assign(cpu.state, { b: 0, c: 0, sp: 0x9000 });
  return { cpu, mem };
}

test('Z80 services two VDP frames through IM 1 and preserves the CP/M FCB', () => {
  const vdp = new Tms9918();
  const { cpu, mem } = machine(
    [
      0xf3,
      0x31,
      0,
      0x90,
      0xed,
      0x56, // DI, LD SP,9000h, IM 1
      0x3e,
      0xe2,
      0xd3,
      0xbf,
      0x3e,
      0x81,
      0xd3,
      0xbf,
      0xfb,
      0x04,
      0x76,
      0x0c,
      0x76, // EI, INC B, HALT, INC C, HALT
    ],
    {
      ioWrite(port, value) {
        assert.equal(port & 255, 0xbf);
        vdp.writeControl(value);
      },
      ioRead(port) {
        assert.equal(port & 255, 0xbf);
        const status = vdp.readStatus();
        assert.equal(status, 0x80);
        return status;
      },
    },
  );
  mem.set([0xdb, 0xbf, 0xfb, 0xed, 0x4d], 0x38); // IN A,(BFh), EI, RETI
  mem.set(Buffer.from('\0GAME    ASM'), 0x5c);
  const fcb = mem.slice(0x5c, 0x80);
  const step = (cycles) => assert.equal(cpu.step(vdp.intAsserted), cycles);
  for (const cycles of [4, 10, 8, 7, 11, 7, 11]) step(cycles);

  for (const resume of [16, 17]) {
    vdp.verticalBlank();
    assert.equal(vdp.intAsserted, true);
    if (resume === 16) {
      step(4);
      step(4);
    }
    assert.equal(cpu.state.b, 1);
    step(13);
    assert.equal(cpu.state.halted, false);
    assert.equal(cpu.state.pc, 0x38);
    assert.equal(vdp.intAsserted, true);
    step(11);
    assert.equal(vdp.intAsserted, false);
    step(4);
    step(14);
    assert.equal(cpu.state.pc, resume);
    assert.equal(cpu.state.sp, 0x9000);
    if (resume === 17) step(4);
    step(4);
    assert.equal(cpu.state.halted, true);
  }
  assert.equal(cpu.state.c, 1);
  assert.deepEqual(mem.slice(0x5c, 0x80), fcb);
});

for (const prefix of [[], [0xfb]]) {
  test(prefix.length ? 'EI then DI cancels deferred acceptance' : 'DI disables INT immediately', () => {
    const { cpu } = machine([...prefix, 0xf3, 0x04]);
    cpu.state.iff1 = cpu.state.iff2 = true;
    if (prefix.length) cpu.step();
    assert.equal(cpu.step(Boolean(prefix.length)), 4);
    assert.equal(cpu.state.iff1, false);
    assert.equal(cpu.state.iff2, false);
    assert.equal(cpu.step(true), 4);
    assert.equal(cpu.state.b, 1);
  });
}

test('a second EI protects the following instruction from pending INT', () => {
  const { cpu } = machine([0xfb, 0xfb, 0x04]);
  cpu.state.imode = 1;
  for (const cycles of [4, 4, 4, 13]) assert.equal(cpu.step(true), cycles);
  assert.equal(cpu.state.b, 1);
  assert.equal(cpu.state.pc, 0x38);
});

test('IM 2 reads the high vector byte at 0000h after FFFFh', () => {
  const { cpu, mem } = machine([0x12]);
  mem[0xffff] = 0x34;
  Object.assign(cpu.state, {
    pc: 0x4567,
    i: 0xff,
    imode: 2,
    iff1: true,
    iff2: true,
    r: 0xff,
  });
  assert.equal(cpu.step(true, 0xff), 19);
  assert.equal(cpu.state.pc, 0x1234);
  assert.equal(cpu.state.r, 0x80);
  assert.equal(cpu.state.iff1, false);
  assert.equal(cpu.state.iff2, false);
  assert.equal(cpu.state.sp, 0x8ffe);
  assert.deepEqual([...mem.slice(0x8ffe, 0x9000)], [0x67, 0x45]);
});

test('IM 0 takes the supplied RST without consuming another program byte', () => {
  const { cpu, mem } = machine([0xfb, 0x00]);
  cpu.step();
  cpu.step();
  assert.equal(cpu.step(true, 0xcf), 13);
  assert.equal(cpu.state.pc, 8);
  assert.deepEqual([...mem.slice(0x8ffe, 0x9000)], [2, 0]);
});

test('HALT continues refreshing memory until a maskable interrupt is accepted', () => {
  const { cpu } = machine([0xfb, 0x76]);
  cpu.state.imode = 1;
  for (const ticks of [4, 4, 4, 4]) assert.equal(cpu.step(), ticks);
  assert.equal(cpu.state.r, 4);
  assert.equal(cpu.state.pc, 2);
  assert.equal(cpu.step(true), 13);
  assert.equal(cpu.state.r, 5);
});

test('the last index prefix selects the register and unused prefixes cost four clocks', () => {
  const { cpu, mem } = machine([0xdd, 0xfd, 0x21, 1, 0x40, 0xfd, 0xcb, 0xfe, 0x46, 0xdd, 0x04]);
  mem[0x3fff] = 1;
  assert.equal(cpu.step(), 18);
  assert.equal(cpu.state.iy, 0x4001);
  assert.equal(cpu.state.ix, 0);
  assert.equal(cpu.step(), 20);
  assert.equal(cpu.state.flags.Z, 0);
  assert.equal(cpu.state.flags.Y, 1);
  assert.equal(cpu.state.flags.X, 1);
  assert.equal(cpu.step(), 8);
  assert.equal(cpu.state.b, 1);
});

test('OUT (C),r sets the address latch used by BIT (HL)', () => {
  for (const bc of [0x0100, 0xffff])
    for (let reg = 0; reg < 8; reg++) {
      const { cpu } = machine([0xed, 0x41 + reg * 8, 0xcb, 0x46], {
        ioWrite(port) {
          assert.equal(port, bc);
        },
      });
      cpu.state.b = bc >> 8;
      cpu.state.c = bc & 255;
      assert.equal(cpu.step(), 12);
      assert.equal(cpu.state.wz, (bc + 1) & 0xffff);
      assert.equal(cpu.step(), 12);
      assert.equal(cpu.state.flags.X | cpu.state.flags.Y, 0);
    }
});

test('INI reads the original BC and OUTI writes with B decremented', () => {
  const { cpu, mem } = machine([0xed, 0xa2, 0xed, 0xa3], {
    ioRead(port) {
      assert.equal(port, 0x03be);
      return 0x84;
    },
    ioWrite(port, byte) {
      assert.equal(port, 0x01be);
      assert.equal(byte, 0x56);
    },
  });
  Object.assign(cpu.state, { b: 3, c: 0xbe, h: 0x40 });
  mem[0x4001] = 0x56;
  assert.equal(cpu.step(), 16);
  assert.equal(mem[0x4000], 0x84);
  assert.equal(cpu.step(), 16);
  assert.equal(cpu.state.l, 2);
});
