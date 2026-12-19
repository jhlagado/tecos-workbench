import { createContainer, parseContainer, volumePayload, type VolumeInfo } from "@tecos/tools/lib/container.mjs";
import { cpmName, CpmVolume } from "@tecos/tools/lib/cpmfs.mjs";
import { buildRecipe } from "@tecos/tools/lib/recipe.mjs";
import { chooseText, fromCard, type TextMode } from "@core/text.mjs";

export type { TextMode };

// A card image as the pages see it: its volumes, each volume's files, and the
// changes the Card page makes. Tecos's own library does the reading and
// writing; a change is made on a copy, so a failure leaves the card as it was.

export type Volume = {
  index: number;
  label: string;
  drive: string | null;
  readOnly: boolean;
  bytes: number;
  /** Free bytes, or null if a damaged directory entry keeps them from being counted. */
  free: number | null;
  fileCount: number;
  /** Why the volume isn't whole, in Tecos's words: its files still list, and each that reads still comes off. */
  problem: string | null;
};

export type CardFile = { name: string; user: number; bytes: number; readOnly: boolean; system: boolean };

const BLOCK = 512;

function volumeOf(image: Uint8Array, v: VolumeInfo) {
  return new CpmVolume(volumePayload(image, v), v.g, { readOnly: v.readOnly });
}

function find(image: Uint8Array, index: number) {
  const v = parseContainer(image).volumes[index];
  if (!v) throw new Error(`the card has no volume ${index + 1}`);
  return v;
}

/** The card's volumes in the container's order. Throws if the image isn't a Tecos card. */
export function readVolumes(image: Uint8Array): Volume[] {
  return parseContainer(image).volumes.map((v) => {
    const cpm = volumeOf(image, v);
    let free: number | null = null;
    let problem: string | null = null;
    try {
      free = cpm.freeBytes();
    } catch (e) {
      problem = e instanceof Error ? e.message : String(e);
    }
    return {
      index: v.index,
      label: v.label,
      drive: v.drive,
      readOnly: v.readOnly,
      bytes: v.g.payloadBytes,
      free,
      fileCount: cpm.list().length,
      problem,
    };
  });
}

export function listFiles(image: Uint8Array, index: number): CardFile[] {
  return volumeOf(image, find(image, index))
    .list()
    .map(({ name, user, bytes, readOnly, system }) => ({ name, user, bytes, readOnly, system }));
}

/**
 * A file's bytes as they come off the card under MODE, by the text rule: as
 * text (by its name and bytes, for "auto") it ends at its ^Z with LF line
 * ends; otherwise every byte of its whole records.
 */
export function readFile(image: Uint8Array, index: number, file: { name: string; user: number }, mode: TextMode = "auto") {
  return fromCard(mode, file.name, volumeOf(image, find(image, index)).read(file.name, { user: file.user }));
}

/** The CP/M name a file from disk takes: upper case, or null if it can't be one. */
export function cardName(name: string) {
  try {
    cpmName(name);
    return name.toUpperCase();
  } catch {
    return null;
  }
}

/**
 * A copy of IMAGE with FILES written to the volume, in user area 0, replacing
 * any of the same name. Under MODE, a text file goes on as CP/M text, with
 * CRLF line ends and a ^Z at its end.
 */
export function writeFiles(image: Uint8Array, index: number, files: { name: string; bytes: Uint8Array }[], mode: TextMode = "auto") {
  const copy = image.slice();
  const volume = volumeOf(copy, find(copy, index));
  for (const file of files) volume.write(file.name, file.bytes, { user: 0, text: chooseText(mode, file.name, file.bytes) });
  return copy;
}

/** A copy of IMAGE without FILES. A file marked read-only is refused, as Tecos refuses it. */
export function deleteFiles(image: Uint8Array, index: number, files: { name: string; user: number }[]) {
  const copy = image.slice();
  const volume = volumeOf(copy, find(copy, index));
  for (const file of files) volume.erase(file.name, file.user);
  return copy;
}

/**
 * A card from a file: the container alone, without anything after it, so a
 * whole SD card read by a disk tool comes in at the card's own size. Throws,
 * saying why, if the file isn't a Tecos card.
 */
export function cardFromFile(bytes: Uint8Array) {
  const info = parseContainer(bytes);
  return bytes.slice(0, info.containerBlocks * BLOCK);
}

/** A new card with nothing on it: SYSTEM on A: and WORK on B:, 2 MiB each. */
export function blankCard() {
  return createContainer([
    { geometry: "G2M", label: "SYSTEM", mount: "A" },
    { geometry: "G2M", label: "WORK", mount: "B" },
  ]);
}

/** How long a starter card's recipe and files may take to download before the build gives up. */
export const STARTER_MS = 15_000;

async function starterFetch(path: string, signal?: AbortSignal) {
  const response = await fetch(`starter/${path}`, { cache: "no-cache", signal });
  if (!response.ok) throw new Error(`starter/${path}: ${response.status}`);
  return response;
}

/**
 * The starter card's recipe, which the build places under starter/: its files'
 * names and SHA-256s, no bytes. SIGNAL, if given, abandons the download.
 */
export async function starterRecipe(signal?: AbortSignal): Promise<unknown> {
  return (await starterFetch("recipe.json", signal)).json();
}

/**
 * The starter card, built from Tecos's recipe (RECIPE, or the build's) and
 * files under starter/. SIGNAL, if given, abandons the downloads.
 */
export async function starterCard(recipe?: unknown, signal?: AbortSignal) {
  const source = recipe ?? (await starterRecipe(signal));
  return buildRecipe(source, async (url) => new Uint8Array(await (await starterFetch(url, signal)).arrayBuffer()));
}
