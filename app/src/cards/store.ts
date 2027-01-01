import { useEffect, useState, useSyncExternalStore } from "react";

import { blankCard, cardFromFile, STARTER_MS, starterCard, starterRecipe } from "@/tecos/card";
import * as db from "./db";
import type { CardRecord, Origin } from "./db";

// The card library as the pages see it: a list to read, a way to subscribe to
// changes, and the commands that change it. The cards live in IndexedDB
// (db.ts); this module keeps the list in memory and writes every change
// through. A direct visit to Cards leaves an empty library alone.

export type Card = CardRecord;
export type { Origin };

type Library = {
  status: "loading" | "ready" | "failed";
  cards: Card[];
  problem: string | null;
  /** The card in the emulator, which only the emulator changes (WB-5). */
  running: string | null;
};

let library: Library = { status: "loading", cards: [], problem: null, running: null };
let loading: Promise<void> | null = null;
// The first visit's starter card, kept if it couldn't be made, so the card to
// run says why.
let firstStarter: Promise<Card> | null = null;
const listeners = new Set<() => void>();

function set(next: Partial<Library>) {
  library = { ...library, ...next };
  listeners.forEach((listener) => listener());
  if (storageListeners.size) void readStorage();
}

const replace = (card: Card) => set({ cards: library.cards.map((c) => (c.id === card.id ? card : c)) });
/** The same after an image save, keeping a name given while it was being stored. */
const replaceImage = (card: Card) => replace({ ...card, name: find(card.id).name });

export function subscribe(listener: () => void) {
  listeners.add(listener);
  loading ??= load();
  return () => {
    listeners.delete(listener);
  };
}

const getLibrary = () => library;
export const useLibrary = () => useSyncExternalStore(subscribe, getLibrary);
export const useCards = () => useLibrary().cards;
export const useCard = (id: string) => useLibrary().cards.find((card) => card.id === id);

export const message = (e: unknown) => (e instanceof Error ? e.message : String(e));

async function load() {
  try {
    const cards = await db.allCards();
    set({ status: "ready", cards });
    if (globalThis.location?.hash !== "#/" && cards.length === 0 && !(await db.getMeta("started"))) {
      await db.setMeta("started", Date.now());
      firstStarter = newStarterCard();
      await firstStarter;
      // Made, it is in the library: only a failure waits for the card to run.
      firstStarter = null;
    }
  } catch (e) {
    set({ status: library.status === "loading" ? "failed" : library.status, problem: message(e) });
  }
}

function newId() {
  for (;;) {
    const id = Array.from(crypto.getRandomValues(new Uint8Array(4)), (b) => b.toString(16).padStart(2, "0")).join("");
    if (!library.cards.some((c) => c.id === id)) return id;
  }
}

/** NAME, or NAME 2, NAME 3 and so on if the library has it already. */
function freeName(name: string) {
  const taken = new Set(library.cards.map((c) => c.name));
  if (!taken.has(name)) return name;
  for (let n = 2; ; n += 1) if (!taken.has(`${name} ${n}`)) return `${name} ${n}`;
}

async function addCard(name: string, origin: Origin, image: Uint8Array, starterRevision?: string) {
  const now = Date.now();
  const card: Card = { id: newId(), name: freeName(name), origin, size: image.length, created: now, lastUsed: now, version: 1, saved: newId() };
  if (starterRevision !== undefined) card.starterRevision = starterRevision;
  await db.saveCard(card, image, null);
  set({ cards: [...library.cards, card], problem: null });
  askToKeep();
  return card;
}

// A starter card takes some seconds to build: the first visit's, and one asked
// for. While one is built, every page says so (Shell's banner).
let making = 0;
const makingListeners = new Set<() => void>();
const setMaking = (step: number) => {
  making += step;
  makingListeners.forEach((listener) => listener());
};
export const isMakingStarter = () => making > 0;
export const useMakingStarter = () =>
  useSyncExternalStore((listener) => (makingListeners.add(listener), () => makingListeners.delete(listener)), isMakingStarter);

export async function newStarterCard() {
  setMaking(1);
  try {
    const { image, revision } = await starterImage();
    return await addCard(`Starter ${revision}`, "starter", image, revision);
  } finally {
    setMaking(-1);
  }
}

export async function newTbugCard() {
  const response = await fetch("tbug-acb58566.img");
  if (!response.ok) throw new Error(`TBUG image unavailable (${response.status})`);
  return addCard("TBUG", "import", await cardFromFile(await response.blob()));
}

export const newBlankCard = () => addCard("Blank card", "blank", blankCard());

/** Add each file that is a Tecos card, and say why for each that isn't. */
export async function importFiles(files: File[]) {
  const added: Card[] = [];
  const refused: { name: string; why: string }[] = [];
  for (const file of files) {
    try {
      const image = await cardFromFile(file);
      added.push(await addCard(file.name.replace(/\.img$/i, ""), "import", image));
    } catch (e) {
      refused.push({ name: file.name, why: message(e) });
    }
  }
  return { added, refused };
}

export async function duplicateCard(id: string) {
  return addCard(`${find(id).name} copy`, "copy", await readImage(id), find(id).starterRevision);
}

/** Refuse to change the card in the emulator: it is the machine's until it is powered off (WB-5). */
function notRunning(id: string) {
  if (library.running === id) throw new Error(`${find(id).name} is in the emulator: power it off there first`);
}

export async function deleteCards(ids: string[]) {
  ids.forEach(notRunning);
  await db.deleteCards(ids);
  if (cached && ids.includes(cached.id)) cached = null;
  set({ cards: library.cards.filter((c) => !ids.includes(c.id)) });
}

export async function renameCard(id: string, name: string) {
  await db.changeCard(id, { name });
  replace({ ...find(id), name });
}

/** Mark the card as used now: run or exported. */
export async function touchCard(id: string) {
  const lastUsed = Date.now();
  await db.changeCard(id, { lastUsed });
  replace({ ...find(id), lastUsed });
}

function find(id: string) {
  const card = library.cards.find((c) => c.id === id);
  if (!card) throw new Error(`no card ${id}`);
  return card;
}

// The image read last, so moving between a card's volumes doesn't read it again.
let cached: { id: string; version: number; image: Uint8Array } | null = null;

export async function readImage(id: string) {
  const card = find(id);
  if (cached?.id === id && cached.version === card.version) return cached.image;
  const image = await db.latestImage(card);
  cached = { id, version: card.version, image };
  return image;
}

/** Save CHANGE's result as the card's next version; the oldest past three goes. */
export async function changeImage(id: string, change: (image: Uint8Array) => Uint8Array) {
  notRunning(id);
  const image = change(await readImage(id));
  const before = find(id);
  const card = { ...before, size: image.length, version: before.version + 1, lastUsed: Date.now(), saved: newId() };
  await db.saveCard(card, image, before);
  cached = { id, version: card.version, image };
  replaceImage(card);
  return image;
}

/**
 * Put the card in the emulator: its image becomes a new version, which the run
 * saves into, so the version from before the run is kept. The emulator gets a
 * copy of its own to run.
 */
export async function beginRun(id: string) {
  const image = await readImage(id);
  const before = find(id);
  const card = { ...before, version: before.version + 1, lastUsed: Date.now(), saved: newId() };
  await db.saveCard(card, image, before);
  cached = { id, version: card.version, image };
  set({ cards: library.cards.map((c) => (c.id === id ? { ...card, name: c.name } : c)), running: id });
  return { image: image.slice(), version: card.version, name: card.name };
}

/** Save the running card's bytes into the run's version. */
export async function saveRun(id: string, version: number, image: Uint8Array) {
  const before = library.cards.find((c) => c.id === id);
  if (!before || before.version !== version) throw new Error("the card is no longer in the library as the emulator started it");
  const card = { ...before, size: image.length, lastUsed: Date.now(), saved: newId() };
  await db.saveCard(card, image, before);
  cached = { id, version, image: image.slice() };
  replaceImage(card);
}

/** The emulator has let the card go. */
export function endRun(id: string) {
  if (library.running === id) set({ running: null });
}

// The starter card being made for the card to run: one at a time, so callers
// that find the library empty together share it.
let starterToRun: Promise<Card> | null = null;

/**
 * The card the emulator would start with: the one used last, or a new starter
 * card, one for every caller waiting on it. On a first visit that is the
 * visit's own starter card, or why it couldn't be made, rather than a second
 * build at once.
 */
export async function cardToRun() {
  await (loading ??= load());
  const last = [...library.cards].sort((a, b) => b.lastUsed - a.lastUsed)[0];
  if (last) return last;
  const first = firstStarter;
  firstStarter = null;
  if (first) return await first;
  starterToRun ??= newStarterCard().finally(() => (starterToRun = null));
  return await starterToRun;
}

// The emulator's bytes for the card it runs, which can be ahead of the last
// save: the emulator gives them here, so Export takes the card as it is now,
// as the Viewer's Save image does.
let runningImage: (() => Uint8Array | null) | null = null;
export function provideRunningImage(give: () => Uint8Array | null) {
  runningImage = give;
}

async function starterImage() {
  const signal = AbortSignal.timeout(STARTER_MS);
  try {
    const recipe = await starterRecipe(signal);
    return { image: await starterCard(recipe, signal), revision: recipe.revision };
  } catch (e) {
    throw signal.aborted ? new Error(`the starter card's files took longer than ${STARTER_MS / 1000} seconds to download`) : e;
  }
}

function downloadImage(image: Uint8Array, name: string) {
  download(new Blob([image as Uint8Array<ArrayBuffer>], { type: "application/octet-stream" }), name);
}

export async function downloadStarter() {
  downloadImage((await starterImage()).image, "starter.img");
}

/** Save the card's image to disk as NAME.img: the emulator's bytes if it is running, else the last version. */
export async function exportCard(id: string) {
  const card = find(id);
  const image = (library.running === id && runningImage?.()) || (await readImage(id));
  downloadImage(image, `${fileName(card.name)}.img`);
  // The file is handed over: the last-used time is bookkeeping, and its
  // failure doesn't make the export one.
  try {
    await touchCard(id);
  } catch (e) {
    console.warn(`Export: ${card.name}'s last-used time wasn't kept: ${message(e)}`);
  }
}

export function download(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = Object.assign(document.createElement("a"), { href: url, download: name });
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

const fileName = (name: string) => name.replace(/[\\/:*?"<>|]+/g, "-").trim() || "card";

/** The card's image, read once for each version, for a page that shows it. */
export function useCardImage(card: Card | undefined) {
  const [state, setState] = useState<{ image: Uint8Array | null; problem: string | null }>({ image: null, problem: null });
  const id = card?.id;
  const version = card?.version;
  const saved = card?.lastUsed;
  useEffect(() => {
    if (!id) return;
    let live = true;
    readImage(id).then(
      (image) => live && setState({ image, problem: null }),
      (e) => live && setState({ image: null, problem: message(e) }),
    );
    return () => {
      live = false;
    };
  }, [id, version, saved]);
  return state;
}

// Whether the browser has promised to keep the site's storage, and how much
// it uses. The status bar shows both: the browser gives no warning before it
// clears a site's storage, and a card kept only here would go with it.

type StorageState = { kept: "unknown" | "persistent" | "may be cleared"; used: number | null };
let storage: StorageState = { kept: "unknown", used: null };
const storageListeners = new Set<() => void>();

async function readStorage() {
  const kept = await navigator.storage?.persisted?.().catch(() => undefined);
  const used = (await navigator.storage?.estimate?.().catch(() => undefined))?.usage ?? null;
  storage = { kept: kept === undefined ? "unknown" : kept ? "persistent" : "may be cleared", used };
  storageListeners.forEach((listener) => listener());
}

/** Ask the browser to keep the library. It decides; the status bar shows its answer. */
function askToKeep() {
  void (async () => {
    if (storage.kept !== "persistent") await navigator.storage?.persist?.().catch(() => false);
    await readStorage();
  })();
}

function subscribeStorage(listener: () => void) {
  storageListeners.add(listener);
  void readStorage();
  return () => {
    storageListeners.delete(listener);
  };
}

export const useStorage = () => useSyncExternalStore(subscribeStorage, () => storage);

/** Bytes as people read them: 512 bytes, 1.5 KB, 14 MiB. */
export function size(bytes: number) {
  if (bytes < 1024) return `${bytes} bytes`;
  if (bytes < 1_048_576) return `${+(bytes / 1024).toFixed(bytes < 10_240 ? 1 : 0)} KB`;
  return `${+(bytes / 1_048_576).toFixed(bytes < 10_485_760 ? 1 : 0)} MiB`;
}
