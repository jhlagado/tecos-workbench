import { useState } from "react";
import { Link } from "wouter";

import { Button } from "@/components/ui/button";
import { mib, useCard } from "@/cards/store";
import { useTitle } from "@/shell/Shell";
import { routes } from "@/shell/routes";
import { NotFound } from "./NotFound";
import { RenameDialog } from "./RenameDialog";

// One card: its volumes down the left and the chosen volume's files on the
// right. The volumes and files come when the library reads card images.
export function CardPage({ id }: { id: string }) {
  const card = useCard(id);
  useTitle(card?.name ?? "No such card");
  const [renaming, setRenaming] = useState(false);

  if (!card) return <NotFound what={`No card called “${id}”.`} />;

  return (
    <div className="flex h-full flex-col">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b px-6 py-4">
        <div>
          <h1 className="text-xl font-semibold">{card.name}</h1>
          <p className="text-muted-foreground text-sm">
            {mib(card.size)} · last used {card.lastUsed}
          </p>
        </div>
        <div className="flex gap-2">
          <Button variant="outline" onClick={() => setRenaming(true)}>
            Rename…
          </Button>
          <Button asChild>
            <Link href={routes.emulator}>Run in emulator</Link>
          </Button>
        </div>
      </div>
      <div className="flex min-h-0 flex-1">
        <section aria-label="Volumes" className="w-56 shrink-0 border-r p-4">
          <h2 className="mb-2 text-sm font-medium">Volumes</h2>
          <p className="text-muted-foreground text-sm">Not read yet.</p>
        </section>
        <section aria-label="Files" className="flex-1 p-4">
          <h2 className="mb-2 text-sm font-medium">Files</h2>
          <p className="text-muted-foreground text-sm">Choose a volume to see its files.</p>
        </section>
      </div>
      <RenameDialog card={renaming ? card : null} onClose={() => setRenaming(false)} />
    </div>
  );
}
