import test from 'node:test';
import assert from 'node:assert/strict';
import { Tms9918 } from '../src/machine/tms9918.mjs';

function control(vdp, low, high) {
  vdp.writeControl(low);
  vdp.writeControl(high);
}

test('VDP frame flag survives masking and multiple frames coalesce', () => {
  const vdp = new Tms9918();
  vdp.verticalBlank();
  assert.equal(vdp.intAsserted, false);
  control(vdp, 0xe2, 0x81);
  assert.equal(vdp.intAsserted, true);
  control(vdp, 0xc2, 0x81);
  assert.equal(vdp.intAsserted, false);
  control(vdp, 0xe2, 0x81);
  assert.equal(vdp.intAsserted, true);
  vdp.verticalBlank();
  assert.equal(vdp.readStatus() & 0x80, 0x80);
  assert.equal(vdp.intAsserted, false);
  assert.equal(vdp.readStatus() & 0x80, 0);
  vdp.verticalBlank();
  assert.equal(vdp.intAsserted, true);
});

test('LIVE can poll with interrupts disabled and status resets the control latch', () => {
  const vdp = new Tms9918();
  control(vdp, 0xc2, 0x81);
  vdp.writeControl(0x20);
  vdp.verticalBlank();
  assert.equal(vdp.intAsserted, false);
  assert.equal(vdp.readStatus() & 0x80, 0x80);
  control(vdp, 0xe2, 0x81);
  assert.equal(vdp.registers[1], 0xe2);
  assert.equal(vdp.intAsserted, false);
});

test('VDP data reads use prefetch and wrap at 16 KB', () => {
  const vdp = new Tms9918();
  control(vdp, 0xff, 0x7f);
  vdp.writeData(42);
  vdp.writeData(57);
  assert.equal(vdp.vram[0], 57);
  control(vdp, 0xff, 0x3f);
  vdp.vram[0x3fff] = 0;
  assert.equal(vdp.readData(), 42);
  assert.equal(vdp.readData(), 57);
});
