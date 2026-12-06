import { useMemo, useState } from "react";
import { useLocation } from "wouter";

import { Button } from "@/components/ui/button";
import { attempt, chooseImport, DeleteCardsDialog, draggingFiles, importCards, startCard, useMakingStarter } from "@/cards/commands";
import { exportCard, useLibrary, type Card } from "@/cards/store";
import { useTitle } from "@/shell/Shell";
import { routes } from "@/shell/routes";
import { CardList, CardTable, type CardActions, type Selection } from "./CardTable";
import { RenameDialog } from "./RenameDialog";

// The front page: every card the Workbench keeps in this browser. A .img file
// dropped anywhere on the page is imported.
export function CardsPage() {
  useTitle("Cards");
  const { status, cards, problem } = useLibrary();
  const [, navigate] = useLocation();
  const [renaming, setRenaming] = useState<Card | null>(null);
  const [deleting, setDeleting] = useState<Card[]>([]);
  const [selection, setSelection] = useState<Selection>({});
  const [dropping, setDropping] = useState(false);

  const actions: CardActions = useMemo(() => ({ onRename: setRenaming, onDelete: (card) => setDeleting([card]) }), []);
  const selected = cards.filter((card) => selection[card.id]);
  const open = (card: Card) => navigate(routes.card(card.id));
  const makingStarter = useMakingStarter();

  return (
    <div
      className="relative flex min-h-full flex-col gap-4 p-4 md:p-6"
      onDragOver={(e) => {
        if (!draggingFiles(e)) return;
        e.preventDefault();
        setDropping(true);
      }}
      onDragLeave={(e) => e.currentTarget === e.target && setDropping(false)}
      onDrop={(e) => {
        if (!draggingFiles(e)) return;
        e.preventDefault();
        setDropping(false);
        void importCards([...(e.dataTransfer?.files ?? [])]);
      }}
    >
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-xl font-semibold">Cards</h1>
          <p className="text-muted-foreground text-sm">
            Every SD card image the Workbench keeps. Open one to see its volumes and files.
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" onClick={chooseImport}>
            Import image…
          </Button>
          <Button variant="outline" onClick={() => startCard("blank", open, navigate)}>
            New blank card
          </Button>
          <Button onClick={() => startCard("starter", open, navigate)} disabled={makingStarter} aria-busy={makingStarter}>
            {makingStarter ? "Making starter card…" : "New starter card"}
          </Button>
        </div>
      </div>

      {status === "loading" && <p className="text-muted-foreground text-sm">Reading the library…</p>}
      {problem && (
        <p role="alert" className="text-destructive text-sm">
          {status === "failed" ? "This browser's card library can't be read" : "The starter card couldn't be made"}:{" "}
          {problem}
        </p>
      )}
      {status === "ready" && cards.length === 0 && !problem && (
        <p className="text-muted-foreground text-sm">
          No cards. New starter card makes one with Tecos and its programs on it.
        </p>
      )}

      {cards.length > 0 && (
        <>
          <div className="flex min-h-9 flex-wrap items-center gap-2">
            <p className="text-muted-foreground text-sm" data-testid="selection">
              {selected.length} of {cards.length} selected
            </p>
            {selected.length > 0 && (
              <>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={async () => {
                    for (const card of selected) if ((await attempt("Export", () => exportCard(card.id))) === null) break;
                  }}
                >
                  Export
                </Button>
                <Button size="sm" variant="outline" onClick={() => setDeleting(selected)}>
                  Delete…
                </Button>
              </>
            )}
          </div>
          <CardTable cards={cards} actions={actions} selection={selection} onSelectionChange={setSelection} />
          <CardList cards={cards} actions={actions} />
        </>
      )}

      <p className="text-muted-foreground hidden text-center text-xs md:block">
        Drop a .img file anywhere on this page to add it to the library.
      </p>
      <p className="text-muted-foreground text-center text-xs" data-testid="viewer-cards">
        A card kept in the Viewer stays there: browsers keep each site's storage apart. Export it from the Viewer and
        import it here.
      </p>
      {dropping && (
        <div className="border-primary bg-background/80 pointer-events-none absolute inset-2 flex items-center justify-center rounded-lg border-2 border-dashed text-sm font-medium">
          Drop to add the card to the library
        </div>
      )}

      <RenameDialog card={renaming} onClose={() => setRenaming(null)} />
      <DeleteCardsDialog
        cards={deleting}
        onClose={() => setDeleting([])}
        onDeleted={() => setSelection((now) => Object.fromEntries(Object.entries(now).filter(([id]) => !deleting.some((c) => c.id === id))))}
      />
    </div>
  );
}
