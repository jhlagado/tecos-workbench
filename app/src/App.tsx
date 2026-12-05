import { useState } from "react";
import { MoreHorizontal } from "lucide-react";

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
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  Menubar,
  MenubarContent,
  MenubarItem,
  MenubarMenu,
  MenubarSeparator,
  MenubarShortcut,
  MenubarSub,
  MenubarSubContent,
  MenubarSubTrigger,
  MenubarTrigger,
} from "@/components/ui/menubar";
import { CardTable, type CardRow } from "./CardTable";

// The first build step (WB-2): shadcn/ui's menu bar, dialog, drop-down menu
// and data table running under Preact. Every command writes what it did to
// the log line, so a browser test can see each one take effect.

const startingCards: CardRow[] = [
  { id: "starter", name: "Starter card", size: 14_680_064, lastUsed: "2026-12-05" },
  { id: "games", name: "Games", size: 9_437_184, lastUsed: "2026-12-01" },
  { id: "blank", name: "Blank card", size: 2_097_152, lastUsed: "2026-11-28" },
  { id: "basic", name: "BASIC work", size: 5_242_880, lastUsed: "2026-11-30" },
];

export function App() {
  const [cards, setCards] = useState(startingCards);
  const [log, setLog] = useState("ready");
  const [renaming, setRenaming] = useState<CardRow | null>(null);
  const [newName, setNewName] = useState("");

  const startRename = (card: CardRow) => {
    setRenaming(card);
    setNewName(card.name);
  };

  const saveRename = () => {
    if (!renaming) return;
    setCards((all) => all.map((c) => (c.id === renaming.id ? { ...c, name: newName } : c)));
    setLog(`renamed ${renaming.id} to ${newName}`);
    setRenaming(null);
  };

  return (
    <div className="flex min-h-screen flex-col">
      <Menubar className="rounded-none border-x-0 border-t-0">
        <MenubarMenu>
          <MenubarTrigger>Card</MenubarTrigger>
          <MenubarContent>
            <MenubarItem onSelect={() => setLog("new starter card")}>
              New starter card <MenubarShortcut>⌘N</MenubarShortcut>
            </MenubarItem>
            <MenubarItem onSelect={() => setLog("import image")}>Import image…</MenubarItem>
            <MenubarSeparator />
            <MenubarSub>
              <MenubarSubTrigger>Export</MenubarSubTrigger>
              <MenubarSubContent>
                <MenubarItem onSelect={() => setLog("export img")}>As .img</MenubarItem>
                <MenubarItem onSelect={() => setLog("export recipe")}>As recipe</MenubarItem>
              </MenubarSubContent>
            </MenubarSub>
          </MenubarContent>
        </MenubarMenu>
        <MenubarMenu>
          <MenubarTrigger>Edit</MenubarTrigger>
          <MenubarContent>
            <MenubarItem onSelect={() => startRename(cards[0])}>Rename…</MenubarItem>
            <MenubarItem onSelect={() => setLog("select all")}>Select all</MenubarItem>
          </MenubarContent>
        </MenubarMenu>
      </Menubar>

      <main className="flex flex-col gap-4 p-6">
        <div className="flex items-center justify-between">
          <h1 className="text-xl font-semibold">Cards</h1>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button variant="outline" size="sm" aria-label="Card actions">
                <MoreHorizontal /> Actions
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              <DropdownMenuLabel>Starter card</DropdownMenuLabel>
              <DropdownMenuSeparator />
              <DropdownMenuItem onSelect={() => startRename(cards[0])}>Rename…</DropdownMenuItem>
              <DropdownMenuItem onSelect={() => setLog("duplicate starter")}>Duplicate</DropdownMenuItem>
              <DropdownMenuItem variant="destructive" onSelect={() => setLog("delete starter")}>
                Delete
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
        </div>

        <CardTable cards={cards} onSelectionChange={(ids) => setLog(`selected ${ids.join(",") || "none"}`)} />

        <p className="text-muted-foreground text-sm" data-testid="log">
          {log}
        </p>
      </main>

      <Dialog open={renaming !== null} onOpenChange={(open) => !open && setRenaming(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Rename card</DialogTitle>
            <DialogDescription>The name shown in the card library.</DialogDescription>
          </DialogHeader>
          <input
            aria-label="Card name"
            className="border-input rounded-md border px-3 py-2 text-sm"
            value={newName}
            onChange={(e) => setNewName(e.currentTarget.value)}
            onKeyDown={(e) => e.key === "Enter" && saveRename()}
          />
          <DialogFooter>
            <DialogClose asChild>
              <Button variant="outline">Cancel</Button>
            </DialogClose>
            <Button onClick={saveRename}>Save</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
