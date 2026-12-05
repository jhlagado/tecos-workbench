import { useState } from "react";

import { useCards, type Card } from "@/cards/store";
import { useTitle } from "@/shell/Shell";
import { CardTable } from "./CardTable";
import { RenameDialog } from "./RenameDialog";

// The front page: every card the application knows.
export function CardsPage() {
  useTitle("Cards");
  const cards = useCards();
  const [renaming, setRenaming] = useState<Card | null>(null);
  const [selected, setSelected] = useState<string[]>([]);

  return (
    <div className="flex flex-col gap-4 p-6">
      <h1 className="text-xl font-semibold">Cards</h1>
      <CardTable cards={cards} onRename={setRenaming} onSelectionChange={setSelected} />
      <p className="text-muted-foreground text-sm" data-testid="selection">
        {selected.length} of {cards.length} selected
      </p>
      <RenameDialog card={renaming} onClose={() => setRenaming(null)} />
    </div>
  );
}
