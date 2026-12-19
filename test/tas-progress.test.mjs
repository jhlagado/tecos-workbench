import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { assembleProgram } from '../tec-os/tools/lib/assemble.mjs';
import { findVolume, parseContainer, volumePayload } from '../tec-os/tools/lib/container.mjs';
import { CpmVolume } from '../tec-os/tools/lib/cpmfs.mjs';
import { card, power, recipeOn, web, DIST } from './lib/page.mjs';

const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const pins = JSON.parse(readFileSync(new URL('../pins.json', import.meta.url), 'utf8'));
web();
const bundled = readFileSync(`${DIST}/starter/files/TAS.COM`);
const expected = pins.files['TAS.COM'];
const limit = 800_000_000;
// The published Snake9 binary, as Tecos's own Snake9 test pins it.
const SNAKE9_SHA = 'c1fa08cc2e19f13a56b41a484a56d9c9d1876ffa2d9ec4a82cdb780b962c3c5d';

test('the bundled card TAS turns progress during Snake9 COM refusal and BIN assembly', { timeout: 300_000 }, async t => {
  const snake = Buffer.from((await assembleProgram(new URL('../tec-os/programs/SNAKE9.ASM', import.meta.url).pathname, { base: 0x4000 })).bytes);
  assert.equal(sha(snake), SNAKE9_SHA, 'the host build is the published game');
  const image = await card(recipeOn('ASM'));
  const v = findVolume(parseContainer(image), 'A');
  const drive = () => new CpmVolume(volumePayload(image, v), v.g);
  assert.equal(sha(bundled), expected);
  assert.equal(sha(drive().read('TAS.COM').subarray(0, bundled.length)), expected);
  const m = power(image, 'vdp', 40);
  m.runUntilChecked(() => m.ready() && /A:ASM>$/.test(m.text()), limit, 'boot');
  const invoke = command => {
    const out = m.command(command, { maxCycles: limit });
    const marks = [...out.matchAll(/([|/\\-])\x08/g)].map(mark => mark[1]);
    assert.ok(marks.length >= 4, 'all four spinner frames reach the console');
    assert.equal(marks.join(''), marks.map((_, i) => '|/-\\'[i % 4]).join(''));
    assert.match(out, / \x08/);
    t.diagnostic(JSON.stringify({ command, frames: marks.length, tas: expected }));
    return out;
  };
  const refusal = invoke('TAS SNAKE9.ASM');
  t.diagnostic(JSON.stringify({ refusal }));
  assert.match(refusal, /COM output selected\. COM must start at 0100H\./);
  assert.ok(!drive().list().some(f => f.name === 'SNAKE9.COM'));
  assert.ok(!drive().list().some(f => f.name === 'SNAKE9.BIN'), 'the card ships no BIN');
  assert.match(invoke('TAS SNAKE9.ASM SNAKE9.BIN'), /SNAKE9.BIN written/);
  const built = Buffer.from(drive().read('SNAKE9.BIN'));
  // The published game, then 00h to the end of its last 128-byte record.
  const padded = Buffer.alloc(Math.ceil(snake.length / 128) * 128);
  snake.copy(padded);
  assert.deepEqual(built, padded, 'the BIN built on the card is the published game, with its last record padded with 00h');
  assert.deepEqual(m.violations, []);
});

test('the bundled TAS accepts bare END without stopping assembly and refuses an operand', { timeout: 120_000 }, async () => {
  const image = await card(recipeOn('ASM'));
  const v = findVolume(parseContainer(image), 'A');
  const drive = () => new CpmVolume(volumePayload(image, v), v.g, { readOnly: false });
  drive().write('ENDOK.ASM', Buffer.from('ORG 100H\n DB 1\n END\n DB 2\n'), { text: true });
  drive().write('ENDBAD.ASM', Buffer.from('ORG 100H\n RET\n END 100H\n'), { text: true });
  const m = power(image, 'vdp', 40);
  m.runUntilChecked(() => m.ready() && /A:ASM>$/.test(m.text()), limit, 'boot');
  assert.match(m.command('TAS'), /usage: TAS INPUT\.ASM \[OUTPUT\.TYP\]/);
  assert.match(m.command('TAS ENDOK'), /ENDOK.COM written/);
  assert.deepEqual([...drive().read('ENDOK.COM').subarray(0, 2)], [1, 2]);
  assert.doesNotMatch(m.command('TAS ENDBAD'), /ENDBAD.COM written/);
  assert.ok(!drive().list().some(f => f.name === 'ENDBAD.COM'));
  assert.equal(m.read(m.sym('PRGCODE')) | (m.read(m.sym('PRGCODE') + 1) << 8), 0xff00);
  assert.deepEqual(m.violations, []);
});
