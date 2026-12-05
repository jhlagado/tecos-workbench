import { useSyncExternalStore } from "react";

// The card library as the pages see it: a list to read, a way to subscribe to
// changes, and the commands that change it. For now it holds sample cards in
// memory; the IndexedDB library replaces the inside of this module, not its
// shape.

export type Card = {
  id: string;
  name: string;
  size: number;
  lastUsed: string;
  origin: "starter" | "import" | "hardware" | "copy";
};

let cards: Card[] = [
  { id: "starter", name: "Starter card", size: 14_680_064, lastUsed: "2026-12-05", origin: "starter" },
  { id: "games", name: "Games", size: 9_437_184, lastUsed: "2026-12-01", origin: "copy" },
  { id: "blank", name: "Blank card", size: 2_097_152, lastUsed: "2026-11-28", origin: "import" },
  { id: "basic", name: "BASIC work", size: 5_242_880, lastUsed: "2026-11-30", origin: "copy" },
];

const listeners = new Set<() => void>();
const changed = () => listeners.forEach((listener) => listener());

export function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

export const getCards = () => cards;

export function renameCard(id: string, name: string) {
  cards = cards.map((card) => (card.id === id ? { ...card, name } : card));
  changed();
}

export function useCards() {
  return useSyncExternalStore(subscribe, getCards);
}

export function useCard(id: string) {
  return useCards().find((card) => card.id === id);
}

export const mib = (bytes: number) => `${Math.round(bytes / 1_048_576)} MiB`;
