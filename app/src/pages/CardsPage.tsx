import { useMemo, useState } from "react";
import { useLocation } from "wouter";

import { Button } from "@/components/ui/button";
import { attempt, chooseImport, DeleteCardsDialog, draggingFiles, importCards, runCard, startCard, useMakingStarter } from "@/cards/commands";
import { downloadStarter, exportCard, newTbugCard, useLibrary, type Card } from "@/cards/store";
import { useStarterRevision } from "@/shell/release";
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
  const [downloading, setDownloading] = useState(false);
  const [creatingTbug, setCreatingTbug] = useState(false);
  const [dropping, setDropping] = useState(false);

  const revision = useStarterRevision();
  const actions: CardActions = useMemo(() => ({ revision: revision ?? undefined, onRename: setRenaming, onDelete: (card) => setDeleting([card]) }), [revision]);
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
        </div>
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" onClick={chooseImport}>
            Import image…
          </Button>
          <Button variant="outline" onClick={() => startCard("blank", open, navigate)}>
            New blank card
          </Button>
        </div>
      </div>

      <section className="space-y-2 rounded-md border p-3 text-sm">
        <h2 className="font-semibold">
          {revision === undefined ? "Checking starter release…" : revision ? `Current release · Starter ${revision}` : "Starter release unavailable"}
        </h2>
        <p>Create a card to run Tecos in this browser. Download the image to write it to an SD card.</p>
        <div className="flex flex-wrap items-center gap-x-4 gap-y-2">
          <Button onClick={() => startCard("starter", open, navigate)} disabled={makingStarter} aria-busy={makingStarter}>
            {makingStarter ? "Making starter card…" : "Create starter card"}
          </Button>
          <button
            className="cursor-pointer underline underline-offset-4 disabled:cursor-wait"
            disabled={downloading}
            aria-busy={downloading}
            onClick={async () => {
              setDownloading(true);
              try {
                await attempt("Download starter image", downloadStarter);
              } finally {
                setDownloading(false);
              }
            }}
          >
            {downloading ? "Preparing starter image…" : "Download starter image (.img)"}
          </button>
          <a className="underline underline-offset-4" href="roms/tecos.rom" download="tecos.bin">Download Tecos ROM (.bin)</a>
          <a className="underline underline-offset-4" href="roms/tecos.hex" download="tecos.hex">Download Tecos ROM (Intel HEX)</a>
        </div>
      </section>

      <div className="flex flex-wrap items-center gap-3 text-sm">
        <Button
          variant="outline"
          disabled={creatingTbug || makingStarter || status !== "ready"}
          aria-busy={creatingTbug}
          onClick={async () => {
            setCreatingTbug(true);
            const card = await attempt("Create TBUG card", newTbugCard);
            setCreatingTbug(false);
            if (card) runCard(card, navigate);
          }}
        >
          {creatingTbug ? "Creating TBUG card…" : "Create TBUG card"}
        </Button>
        <p>Experimental debugger. At the prompt, run <code>CON VDP 32</code> then <code>TBUG FLIGHT</code>.</p>
      </div>

      {status === "loading" && <p className="text-muted-foreground text-sm">Reading the library…</p>}
      {problem && (
        <p role="alert" className="text-destructive text-sm">
          {status === "failed" ? "This browser's card library can't be read" : "The starter card couldn't be made"}:{" "}
          {problem}
        </p>
      )}
      {status === "ready" && cards.length === 0 && !problem && !makingStarter && (
        <p className="text-muted-foreground text-sm">
          No cards yet. Create a starter card to save a copy here.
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
        Drop a .img file here to add it.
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
