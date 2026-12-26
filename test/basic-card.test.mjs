// The page's card and machine: the BASIC and ASM volumes' files, and what a
// program writes reaching the card image while it waits.

import { test } from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { assembleProgram } from "../tec-os/tools/lib/assemble.mjs";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { findVolume, parseContainer, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { fontBytes } from "../tec-os/tools/lib/font.mjs";
import { keyInput, pumpKeys } from "../src/keys.mjs";
import { card, power, recipe, recipeOn } from "./lib/page.mjs";
import { ROOT } from "./lib/root.mjs";

const LIMIT = 400_000_000; // Per-step cycle limit.
const FILES = ["BASEC.COM", "BASEC.RTL", "TIMES.BAS", "BOUNCE.BAS", "DEMO.ASM"];

/** A: on IMAGE. */
function driveA(image) {
  const v = findVolume(parseContainer(image), "A");
  return new CpmVolume(volumePayload(image, v), v.g, { readOnly: false });
}

/** Drive LETTER's volume on IMAGE, writable. */
function volumeOf(image, letter) {
  const v = findVolume(parseContainer(image), letter);
  return new CpmVolume(volumePayload(image, v), v.g, { readOnly: false });
}

/** A:'s file names on IMAGE. */
const names = (image) => driveA(image).list().map((f) => f.name);

/** Type S, each key when asked, then run until M waits with nothing queued and DONE holds. */
function keys(m, s, what, done) {
  m.enqueueInput(s, "matrix");
  m.runUntilChecked(() => (m.pumpInput(), !m.pending?.length && m.waitingForInput() && done()), LIMIT, what);
}

test("the page's card holds BASEC.COM, BASEC.RTL, TIMES.BAS, BOUNCE.BAS and DEMO.ASM on the BASIC and ASM volumes", async () => {
  const declared = recipe().components.flatMap((c) => c.files.map((f) => f.name));
  for (const name of FILES) assert.ok(declared.includes(name), `${name} in the starter recipe`);
  const image = await card(recipeOn("BASIC")), asm = await card(recipeOn("ASM"));
  const onA = names(image), onAsm = names(asm);
  for (const name of FILES.slice(0, 4)) assert.ok(onA.includes(name), `${name} on BASIC`);
  assert.ok(onAsm.includes("DEMO.ASM"), "DEMO.ASM on ASM");
  const source = Buffer.from(readFileSync(resolve(ROOT, "tec-os/programs/DEMO.ASM"), "utf8").replace(/\n/g, "\r\n") + "\x1a", "latin1");
  const demo = Buffer.from(driveA(asm).read("DEMO.ASM"));
  assert.deepEqual(demo.subarray(0, source.length), source, "DEMO.ASM is the demo's source as CP/M text");
  assert.ok(!declared.includes("DEMO.COM") && !onAsm.includes("DEMO.COM"), "no DEMO.COM: TAS DEMO makes it");
});


test("in the page's machine, a native program closes sixteen pages onto A: before the prompt", { timeout: 300_000 }, async () => {
  const image = await card();
  // Make the tail's file, write 32 sequential records from 0200h, close, return.
  const code = [0x11,0x5c,0,0x0e,22,0xcd,5,0,0x21,0,2,0x06,32,
    0xc5,0xe5,0xeb,0x0e,26,0xcd,5,0,0x11,0x5c,0,0x0e,21,0xcd,5,0,
    0xe1,0x11,0x80,0,0x19,0xc1,0x10,0xe8,0x11,0x5c,0,0x0e,16,0xcd,5,0,0xc9];
  const writer = new Uint8Array(0x1100);writer.set(code);
  const byte = a => (a * 7) & 0xff;
  for (let i=0;i<4096;i++) writer[0x100+i]=byte(0x200+i);
  driveA(image).write("WRITE16.COM",writer);
  const m = power(image,"vdp",40);
  m.runUntilChecked(()=>m.ready()&&m.screen().some(l=>l.trimEnd()==="A:SYSTEM>"),LIMIT,"the prompt");
  m.command("WRITE16 X.COM");
  const saved=driveA(image).read("X.COM");
  assert.equal(saved.length,4096,"16 pages");
  assert.ok(saved.every((b,i)=>b===byte(0x200+i)),"all pages' bytes");
  assert.deepEqual(m.violations,[]);
});

/**
 * Run W SAMPLE.ASM on DRIVE, logged there,
 * with SAMPLE.ASM on that drive: W opens
 * the file named in its tail, sets the
 * DMA to 0200h, writes record 0 at
 * random, waits for a key at BDOS 1 and
 * returns. The card image must hold the
 * new record while W waits, and at the
 * prompt.
 */
async function recordAtKeyWait(drive) {
  const image = await card();
  const code = [
    0x11, 0x5c, 0x00, 0x0e, 0x0f, 0xcd, 0x05, 0x00,
    0x11, 0x00, 0x02, 0x0e, 0x1a, 0xcd, 0x05, 0x00,
    0xaf, 0x32, 0x7d, 0x00, 0x32, 0x7e, 0x00, 0x32, 0x7f, 0x00,
    0x11, 0x5c, 0x00, 0x0e, 0x22, 0xcd, 0x05, 0x00,
    0x0e, 0x01, 0xcd, 0x05, 0x00, 0xc9,
  ];
  const record = Array.from({ length: 128 }, (_, i) => 0x41 + (i % 26));
  const com = new Uint8Array(0x180);
  com.set(code);
  com.set(record, 0x100);
  driveA(image).write("W.COM", com);
  const on = volumeOf(image, drive);
  if (drive !== "A") on.write("SAMPLE.ASM", driveA(image).read("SAMPLE.ASM"));
  const m = power(image, "vdp", 40);
  m.runUntilChecked(() => m.ready() && m.screen().some((l) => l.trimEnd() === "A:SYSTEM>"), LIMIT, "the prompt");
  const prompt = new RegExp(`${drive}:[A-Z]+>$`);
  if (drive !== "A") m.command(`${drive}:`, { prompt });
  const first = () => Array.from(volumeOf(image, drive).read("SAMPLE.ASM").subarray(0, 128));
  assert.notDeepEqual(first(), record, "SAMPLE.ASM's first record before");
  m.type("W SAMPLE.ASM\r");
  const fncin = m.sym("FNCIN");
  let entered = false;
  m.runUntil(() => (entered ||= m.pc === fncin, entered && m.waitingForInput()), LIMIT, "the program's BDOS 1");
  assert.deepEqual(first(), record, "the new record in the card image while the program waits");
  const mark = m.output.length;
  m.type("x");
  m.runUntil(() => m.ready() && prompt.test(m.text(mark)), LIMIT, "the prompt");
  assert.deepEqual(first(), record, "and at the prompt");
  assert.deepEqual(m.violations, []);
}

test("in the page's machine, a record a program writes into an existing block of A: is in the card image while the program waits at BDOS 1", { timeout: 300_000 }, () => recordAtKeyWait("A"));

test("in the page's machine, logged on B:, which is then the drive written behind, a record a program writes into a file there is in the card image while the program waits at BDOS 1", { timeout: 300_000 }, () => recordAtKeyWait("B"));

