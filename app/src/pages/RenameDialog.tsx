import { useEffect, useState } from "react";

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
import { attempt } from "@/cards/commands";
import { renameCard, type Card } from "@/cards/store";

// Renames one card. Closing without Save, by Cancel or Escape, changes nothing.
export function RenameDialog({ card, onClose }: { card: Card | null; onClose: () => void }) {
  const [name, setName] = useState("");
  useEffect(() => setName(card?.name ?? ""), [card]);

  const save = () => {
    const trimmed = name.trim();
    if (card && trimmed && trimmed !== card.name) void attempt("Rename", () => renameCard(card.id, trimmed));
    onClose();
  };

  return (
    <Dialog open={card !== null} onOpenChange={(open) => !open && onClose()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Rename card</DialogTitle>
          <DialogDescription>The name shown in the card library.</DialogDescription>
        </DialogHeader>
        <input
          aria-label="Card name"
          className="border-input rounded-md border bg-transparent px-3 py-2 text-sm"
          value={name}
          onChange={(e) => setName(e.currentTarget.value)}
          onKeyDown={(e) => e.key === "Enter" && save()}
        />
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="outline">Cancel</Button>
          </DialogClose>
          <Button onClick={save}>Save</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
