import { useSyncExternalStore, type ReactNode } from "react";
import { toast } from "sonner";

import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import * as emulator from "@/emulator/emulator.mjs";
import { routes } from "@/shell/routes";
import { deleteCards, importFiles, message, newBlankCard, newStarterCard, type Card } from "./store";

// The library's commands as the menu bar, the Cards page and the drop zone
// give them: each reports what it did, or why it couldn't, in a toast.

/** Run COMMAND, toast its failure, and give its result or null. */
export async function attempt<T>(what: string, command: () => Promise<T>) {
  try {
    return await command();
  } catch (e) {
    toast.error(`${what} failed`, { description: message(e) });
    return null;
  }
}

// A starter card takes some seconds to build. While it does, the buttons
// that make one say so and a toast says it is under way.
let making = false;
const makingListeners = new Set<() => void>();
const setMaking = (value: boolean) => {
  making = value;
  for (const listener of makingListeners) listener();
};
export const useMakingStarter = () =>
  useSyncExternalStore(
    (listener) => (makingListeners.add(listener), () => makingListeners.delete(listener)),
    () => making,
  );

/**
 * New starter card: made, then put in the emulator and shown running there.
 * New blank card: made and opened, as it has nothing to boot.
 */
export async function startCard(kind: "starter" | "blank", open: (card: Card) => void, navigate: (to: string) => void) {
  if (kind === "blank") {
    const card = await attempt("New blank card", newBlankCard);
    if (card) {
      toast.success(`${card.name} added`);
      open(card);
    }
    return;
  }
  if (making) return;
  setMaking(true);
  const progress = toast.loading("Making a new starter card…");
  let card: Card | null;
  try {
    card = await attempt("New starter card", newStarterCard);
  } finally {
    toast.dismiss(progress);
    setMaking(false);
  }
  if (card) {
    toast.success(`${card.name} added, and running in the emulator`);
    runCard(card, navigate);
  }
}

/** Put CARD in the emulator, powering off whatever is in it (WB-5), and go there. */
export function runCard(card: Card, navigate: (to: string) => void) {
  if (emulator.snapshot().card?.id !== card.id) void emulator.insert(card.id);
  navigate(routes.emulator);
}

/** Add the files that are Tecos cards; say which weren't, and why. */
export async function importCards(files: File[]) {
  const done = await attempt("Import", () => importFiles(files));
  if (!done) return;
  if (done.added.length === 1) toast.success(`${done.added[0].name} added`);
  else if (done.added.length > 1) toast.success(`${done.added.length} cards added`);
  for (const { name, why } of done.refused) toast.error(`${name} isn't a Tecos card`, { description: why });
}

// One hidden file chooser for every Import command on the page.
let chooser: HTMLInputElement | null = null;
export const chooseImport = () => chooser?.click();

export function ImportChooser() {
  return (
    <input
      ref={(el) => {
        chooser = el;
      }}
      type="file"
      accept=".img,application/octet-stream"
      multiple
      hidden
      data-testid="import-chooser"
      onChange={(e) => {
        const files = [...(e.currentTarget.files ?? [])];
        e.currentTarget.value = "";
        if (files.length) void importCards(files);
      }}
    />
  );
}

/** Files dragged over a region, if they are files. */
export const draggingFiles = (e: { dataTransfer: DataTransfer | null }) => e.dataTransfer?.types.includes("Files") ?? false;

/** A question with a destructive answer, asked before doing it. */
export function ConfirmDialog({
  open,
  title,
  children,
  action,
  onConfirm,
  onClose,
}: {
  open: boolean;
  title: string;
  children: ReactNode;
  action: string;
  onConfirm: () => void;
  onClose: () => void;
}) {
  return (
    <Dialog open={open} onOpenChange={(next) => !next && onClose()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{title}</DialogTitle>
          <DialogDescription>{children}</DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="outline">Cancel</Button>
          </DialogClose>
          <Button
            variant="destructive"
            onClick={() => {
              onConfirm();
              onClose();
            }}
          >
            {action}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

/** Asks before deleting CARDS, with everything each kept. */
export function DeleteCardsDialog({ cards, onClose, onDeleted }: { cards: Card[]; onClose: () => void; onDeleted?: () => void }) {
  const one = cards.length === 1;
  return (
    <ConfirmDialog
      open={cards.length > 0}
      title={one ? `Delete ${cards[0].name}?` : `Delete ${cards.length} cards?`}
      action="Delete"
      onClose={onClose}
      onConfirm={async () => {
        const ids = cards.map((c) => c.id);
        if ((await attempt("Delete", () => deleteCards(ids))) === null) return;
        toast.success(one ? `${cards[0].name} deleted` : `${cards.length} cards deleted`);
        onDeleted?.();
      }}
    >
      {one ? "The card and the versions it kept" : "The cards and the versions they kept"} go from this browser. A
      copy exported to disk stays.
    </ConfirmDialog>
  );
}
