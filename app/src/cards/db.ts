// The card library in IndexedDB: a record for each card, and its images, the
// last KEEP versions of each (WB-14). A change adds a version and drops the
// oldest past KEEP in the same transaction, so a card never has none.

import { LIBRARY } from "@/edition";

export type Origin = "starter" | "blank" | "import" | "copy";

export type CardRecord = {
  id: string;
  name: string;
  origin: Origin;
  starterRevision?: string;
  size: number;
  created: number;
  lastUsed: number;
  version: number;
  /** Which save the image is from: new with each, so a tab can tell its copy is old. Older records have none. */
  saved?: string;
};

type VersionRecord = { card: string; version: number; saved: number; image: ArrayBuffer };

export const KEEP = 3;
const DB = LIBRARY;
const CARDS = "cards";
const VERSIONS = "versions";
const META = "meta";

let opening: Promise<IDBDatabase> | null = null;

function open() {
  opening ??= new Promise((resolve, reject) => {
    const request = indexedDB.open(DB, 1);
    request.onupgradeneeded = () => {
      const db = request.result;
      db.createObjectStore(CARDS, { keyPath: "id" });
      db.createObjectStore(VERSIONS, { keyPath: ["card", "version"] });
      db.createObjectStore(META);
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => {
      opening = null;
      reject(request.error);
    };
  });
  return opening;
}

const done = (tx: IDBTransaction) =>
  new Promise<void>((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
    tx.onabort = () => reject(tx.error ?? new Error("the change to the library was abandoned"));
  });

const result = <T>(request: IDBRequest<T>) =>
  new Promise<T>((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });

const own = (image: Uint8Array): ArrayBuffer =>
  image.byteOffset === 0 && image.byteLength === image.buffer.byteLength && image.buffer instanceof ArrayBuffer
    ? image.buffer
    : image.slice().buffer;

export async function allCards() {
  const db = await open();
  return result(db.transaction(CARDS).objectStore(CARDS).getAll() as IDBRequest<CardRecord[]>);
}

/** Whether the library has been set up before, so a first visit is told from an emptied library. */
export async function getMeta(key: string) {
  const db = await open();
  return result(db.transaction(META).objectStore(META).get(key));
}

export async function setMeta(key: string, value: unknown) {
  const db = await open();
  const tx = db.transaction(META, "readwrite");
  tx.objectStore(META).put(value, key);
  await done(tx);
}

/** The card's newest image. */
export async function latestImage(card: CardRecord) {
  const db = await open();
  const found = await result(db.transaction(VERSIONS).objectStore(VERSIONS).get([card.id, card.version]) as IDBRequest<VersionRecord | undefined>);
  if (!found) throw new Error(`${card.name} has no saved image`);
  return new Uint8Array(found.image);
}

/** Change only FIELDS of the stored card, so nothing another tab saved is undone. */
export async function changeCard(id: string, fields: Partial<Pick<CardRecord, "name" | "lastUsed">>) {
  const db = await open();
  const tx = db.transaction(CARDS, "readwrite");
  const stored = await result(tx.objectStore(CARDS).get(id) as IDBRequest<CardRecord | undefined>);
  if (!stored) throw new Error("the card was deleted in another tab");
  tx.objectStore(CARDS).put({ ...stored, ...fields });
  await done(tx);
}

/**
 * Store RECORD and its IMAGE, dropping versions past KEEP. BEFORE is the
 * record this tab last had, or null for a new card. Another tab may have
 * stored an image since, so the stored one has to be BEFORE's. The name is
 * the stored one, which another tab may have changed.
 */
export async function saveCard(record: CardRecord, image: Uint8Array, before: CardRecord | null) {
  const db = await open();
  const tx = db.transaction([CARDS, VERSIONS], "readwrite");
  const stored = await result(tx.objectStore(CARDS).get(record.id) as IDBRequest<CardRecord | undefined>);
  if (stored?.version !== before?.version || stored?.saved !== before?.saved) {
    throw new Error(`${record.name} was opened or changed in another tab${before?.version === record.version ? "" : ". Reload this page to use it"}`);
  }
  const versions = tx.objectStore(VERSIONS);
  versions.put({ card: record.id, version: record.version, saved: Date.now(), image: own(image) } satisfies VersionRecord);
  const oldest = record.version - KEEP;
  if (oldest >= 0) versions.delete(IDBKeyRange.bound([record.id, 0], [record.id, oldest]));
  tx.objectStore(CARDS).put({ ...record, name: stored?.name ?? record.name });
  await done(tx);
}

/** Remove the cards and every version they kept. */
export async function deleteCards(ids: string[]) {
  const db = await open();
  const tx = db.transaction([CARDS, VERSIONS], "readwrite");
  for (const id of ids) {
    tx.objectStore(CARDS).delete(id);
    tx.objectStore(VERSIONS).delete(IDBKeyRange.bound([id, 0], [id, Infinity]));
  }
  await done(tx);
}
