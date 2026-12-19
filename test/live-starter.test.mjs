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
const CORE = ["STARTUP.CMD", "SHELL.COM", "VDP.SVC", "GLCD.SVC", "MON3.SVC", "MRUN.COM", "TAS.COM", "TED.COM", "TC.COM",
  "LIVE.SVC", "LIVEED.SVC", "LIVEDBG.SVC", "LIVEDSK.SVC", "LIVEDBG.HLP", "LIVEX.COM"];
const OWN = {
  SYSTEM: ["SAMPLE.ASM", "DIGTONE.INC", "HELLO.COM", "HELLO.TBG"],
  ASM: ["SAMPLE.ASM", "DIGTONE.INC", "DEMO.ASM", "RTC.INC", "LIFE.ASM", "HELLO3.ASM", "M3DEMO.ASM", "SNAKE9.ASM"],
  BASIC: ["BAZ.COM", "BAZC.COM", "BAZC.RTL", "TIMES.BAS", "LIFE.BAS", "BOUNCE.BAS", "CAVERNS.BAS", "CAVERNS.TXT"],
};

test("the page builds the pinned Tecos image: four volumes, one core with LIVE and the transient shell on each boot volume", async () => {
  const image = await card();
  const pinned = readFileSync(new URL("../tec-os/dist/starter.img", import.meta.url));
  assert.ok(pinned.equals(image), "the page and Tecos build the same disk");
  assert.deepEqual(parseContainer(image).volumes.map(v => v.label), ["SYSTEM", "WORK", "ASM", "BASIC"]);
  for (const [label, own] of Object.entries(OWN)) {
    const fs = volume(image, label);
    const files = fs.list({ user: 0 }).map(f => f.name).sort();
    assert.deepEqual(files, [...CORE, ...own].sort(), label + "'s files");
    assert.deepEqual(lines(fs), ["SHELL.COM", "VDP.SVC", "GLCD.SVC"]);
  }
  assert.deepEqual(volume(image, "WORK").list(), []);
});

test("display changes keep the saved shell choice, startup chain and project", async () => {
  const starter = await card();
  for (const shell of ["SHELL.COM", "SHELL.SVC", ""]) {
    const image = starter.slice();
    const a = volume(image, "A");
    // Only the directory entry matters for a saved card's display selection.
    if (shell !== "SHELL.COM") {
      a.erase("SHELL.COM");
      a.write("SHELL.SVC", Uint8Array.of(0));
    }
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
