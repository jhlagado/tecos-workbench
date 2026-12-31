import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderVdp } from '../src/vdp.mjs';
import { Tms9918 } from '../src/machine/tms9918.mjs';

function render(vdp) {
  const image = { data: new Uint8ClampedArray(256 * 192 * 4) };
  renderVdp(image, vdp);
  return (x, y) => {
    const i = (y * 256 + x) * 4;
    return [...image.data.slice(i, i + 4)];
  };
}
const white = [255, 255, 255, 255];
const green = [33, 200, 66, 255];

test('Graphics II selects patterns and colours independently in each screen third', () => {
  const vdp = new Tms9918();
  vdp.registers.set([2, 0x40, 6, 255, 3, 0x36, 0, 1]);
  vdp.vram[0x1b00] = 208;
  vdp.vram[0x0800] = 128;
  vdp.vram[0x2800] = 0xf2;
  vdp.vram[0x3000] = 0x12;
  const pixel = render(vdp);
  assert.deepEqual(pixel(0, 64), white);
  assert.deepEqual(pixel(1, 64), green);
  assert.deepEqual(pixel(0, 128), green);
  vdp.registers[4] = 0;
  assert.deepEqual(render(vdp)(0, 64), green);
});

test('multicolour uses two four-pixel blocks per byte', () => {
  const vdp = new Tms9918();
  vdp.registers.set([0, 0x48, 6, 0, 0, 0x36, 0, 1]);
  vdp.vram[0x1b00] = 208;
  vdp.vram[2] = 0xf2;
  vdp.vram[3] = 0x2f;
  const pixel = render(vdp);
  assert.deepEqual(pixel(3, 11), white);
  assert.deepEqual(pixel(4, 11), green);
  assert.deepEqual(pixel(3, 12), green);
});
