import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { prepareCard } from "../tec-os/host/card.mjs";
import { parseContainer, findVolume, volumePayload } from "../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../tec-os/tools/lib/cpmfs.mjs";
import { card } from "./lib/assets.mjs";

function volume(image, label) {
  const v = findVolume(parseContainer(image), label);
  return new CpmVolume(volumePayload(image, v), v.g);
}

const lines = fs => Buffer.from(fs.read("STARTUP.CMD")).toString("latin1").split("\x1a")[0].trim().split("\r\n");

// The tidy starter card (KD-527): one core on every boot volume, each
// volume's own files beside it, and WORK empty.
const CORE = ["STARTUP.CMD", "SHELL.COM", "HELP.COM", "VDP.SVC", "GLCD.SVC", "MON3.SVC", "TAS.COM", "TED.COM", "CMDR.COM",
  "LIVE.SVC", "LIVEED.SVC", "LIVEOV1.SVC", "LIVEOV2.SVC", "LIVEOV3.SVC", "LIVEOV4.SVC", "LIVEDBG.SVC",
  "LIVEIDX.SVC", "LIVEDSK.SVC", "LIVESAV.SVC", "LIVE.HLP", "LIVEX.COM"];
const OWN = {
  SYSTEM: ["SAMPLE.ASM", "DIGTONE.INC", "HELLO.COM", "HELLO.TBG"],
  ASM: ["SAMPLE.ASM", "DIGTONE.INC", "DEMO.ASM", "RTC.INC", "LIFE.ASM", "HELLO3.ASM", "M3DEMO.ASM", "SNAKE9.ASM"],
  BASIC: ["BASE.COM", "BASEC.COM", "BASEC.RTL", "TIMES.BAS", "LIFE.BAS", "BOUNCE.BAS", "CAVERNS.BAS", "CAVERNS.TXT"],
};

test("the page builds the pinned Tecos image: one core with LIVE and the transient shell on each boot volume", async () => {
  const image = await card();
  const pinned = readFileSync(new URL("../tec-os/dist/starter.img", import.meta.url));
  assert.ok(pinned.equals(image), "the page and Tecos build the same disk");
  assert.deepEqual(parseContainer(image).volumes.map(v => v.label), ["SYSTEM", "WORK", "ASM", "BASIC", "CMDR", "TED", "TAS"]);
  for (const [label, own] of Object.entries(OWN)) {
    const fs = volume(image, label);
    const files = fs.list({ user: 0 }).map(f => f.name).sort();
    assert.deepEqual(files, [...CORE, ...own].sort(), label + "'s files");
    assert.deepEqual(lines(fs), ["SHELL.COM", "VDP.SVC", "GLCD.SVC", "HELP /S"]);
  }
  assert.deepEqual(volume(image, "WORK").list(), []);
  // The source volumes: ABI.INC is on two of them, not the same file.
  const abi = (label) => Buffer.from(volume(image, label).read("ABI.INC"));
  assert.ok(!abi("CMDR").equals(abi("TED")), "each its own ABI.INC");
  for (const [label, entry] of [["CMDR", "TC.ASM"], ["TED", "TED.ASM"], ["TAS", "TAS.ASM"]]) {
    const files = volume(image, label).list().map(f => f.name);
    for (const name of [entry, "BUILD.CMD"]) assert.ok(files.includes(name), `${label}:${name}`);
    assert.deepEqual(files.filter(f => !/\.(ASM|INC|CMD)$/.test(f)), [], `${label} holds only source`);
  }
});

test("display changes keep the saved shell choice, startup chain and project", async () => {
  const starter = await card();
  // SHELL.COM, or the bare prompt of a card without it.
  for (const shell of ["SHELL.COM", ""]) {
    const image = starter.slice();
    const a = volume(image, "A");
    if (!shell) a.erase("SHELL.COM");
    const chain = ["ECHO Boot &CON VDP 80!ECHO Ready", "! &ECHO blocked"];
    a.write("STARTUP.CMD", Buffer.from([shell, "CON VDP 80", ...chain, "\x1a"].filter(Boolean).join("\r\n")));
    const project = a.read("HELLO.TBG");
    for (const [board, line] of [["lcd", ""], ["glcd", "CON GLCD"], ["tms", "CON VDP 40"]]) {
      assert.equal(prepareCard(image, board, 40).problem, null);
      const current = volume(image, "A");
      assert.deepEqual(lines(current), [shell, line, ...chain].filter(Boolean));
      assert.deepEqual(current.read("HELLO.TBG"), project);
      assert.equal(current.list().some(f => f.name === "SHELL.COM"), shell === "SHELL.COM");
    }
  }
});
