import { useMemo } from "react";
import { Link, useLocation } from "wouter";
import { ArrowUpDown, MoreHorizontal } from "lucide-react";
import {
  createColumnHelper,
  createSortedRowModel,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_alphanumeric,
  tableFeatures,
  useTable,
} from "@tanstack/react-table";

import { Button } from "@/components/ui/button";
import { Checkbox } from "@/components/ui/checkbox";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { attempt, runCard } from "@/cards/commands";
import { duplicateCard, exportCard, size, type Card } from "@/cards/store";
import { routes } from "@/shell/routes";

// The card library as a table: select, sort, open a card, and each row's
// commands in its own menu. TanStack Table 9: the features live at module
// scope and the columns are memoised, so the row models stay stable between
// renders.

const features = tableFeatures({
  rowSortingFeature,
  rowSelectionFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { alphanumeric: sortFn_alphanumeric },
});
const helper = createColumnHelper<typeof features, Card>();

const origins: Record<Card["origin"], string> = {
  starter: "The starter",
  blank: "A blank card",
  import: "An imported file",
  copy: "A copy",
};

/** Today at 10:15, or 30 Nov 2026. */
export function when(time: number) {
  const date = new Date(time);
  if (date.toDateString() === new Date().toDateString())
    return `Today, ${date.toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" })}`;
  return date.toLocaleDateString(undefined, { day: "numeric", month: "short", year: "numeric" });
}

function Origin({ card, revision }: { card: Card; revision?: string }) {
  if (!card.starterRevision) return <>{origins[card.origin]}</>;
  return (
    <span className="block text-xs">
      Based on Starter {card.starterRevision}
      {card.starterRevision === revision && <span className="ml-2 rounded bg-muted px-1.5 py-0.5 font-medium">Latest</span>}
    </span>
  );
}

export type CardActions = { revision?: string; onRename: (card: Card) => void; onDelete: (card: Card) => void };

type Sortable = { toggleSorting: (desc: boolean) => void; getIsSorted: () => false | "asc" | "desc" };

function SortHeader({ label, column }: { label: string; column: Sortable }) {
  return (
    <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === "asc")}>
      {label} <ArrowUpDown />
    </Button>
  );
}

export function RowActions({ card, onRename, onDelete }: { card: Card } & CardActions) {
  const [, navigate] = useLocation();
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <Button variant="ghost" size="icon" aria-label={`Commands for ${card.name}`}>
          <MoreHorizontal />
        </Button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end">
        <DropdownMenuItem onSelect={() => navigate(routes.card(card.id))}>Open</DropdownMenuItem>
        <DropdownMenuItem onSelect={() => runCard(card, navigate)}>Run in emulator</DropdownMenuItem>
        <DropdownMenuItem onSelect={() => onRename(card)}>Rename…</DropdownMenuItem>
        <DropdownMenuItem onSelect={() => attempt("Duplicate", () => duplicateCard(card.id))}>Duplicate</DropdownMenuItem>
        <DropdownMenuItem onSelect={() => attempt("Export", () => exportCard(card.id))}>Export image</DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuItem variant="destructive" onSelect={() => onDelete(card)}>
          Delete…
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

function makeColumns(actions: CardActions) {
  return helper.columns([
    helper.display({
      id: "select",
      header: ({ table }) => (
        <Checkbox
          aria-label="Select all"
          checked={table.getIsAllRowsSelected() || (table.getIsSomeRowsSelected() && "indeterminate")}
          onCheckedChange={(value) => table.toggleAllRowsSelected(!!value)}
        />
      ),
      cell: ({ row }) => (
        <Checkbox
          aria-label={`Select ${row.original.name}`}
          checked={row.getIsSelected()}
          onCheckedChange={(value) => row.toggleSelected(!!value)}
        />
      ),
    }),
    helper.accessor("name", {
      header: ({ column }) => <SortHeader label="Name" column={column} />,
      cell: ({ row }) => (
        <Link href={routes.card(row.original.id)} className="font-medium hover:underline">
          {row.original.name}
        </Link>
      ),
      sortFn: "alphanumeric",
    }),
    helper.accessor("size", {
      header: ({ column }) => <SortHeader label="Size" column={column} />,
      cell: ({ getValue }) => size(getValue()),
    }),
    helper.accessor("lastUsed", {
      header: ({ column }) => <SortHeader label="Last used" column={column} />,
      cell: ({ getValue }) => when(getValue()),
    }),
    helper.accessor("origin", { header: "Came from", cell: ({ row }) => <Origin card={row.original} revision={actions.revision} /> }),
    helper.display({ id: "actions", cell: ({ row }) => <RowActions card={row.original} {...actions} /> }),
  ]);
}

export type Selection = Record<string, true>;

export function CardTable({
  cards,
  actions,
  selection,
  onSelectionChange,
}: {
  cards: Card[];
  actions: CardActions;
  selection: Selection;
  onSelectionChange: (selection: Selection) => void;
}) {
  const columns = useMemo(() => makeColumns(actions), [actions]);
  // The page owns the selection, so a deleted card leaves it.
  const table = useTable({
    features,
    columns,
    data: cards,
    getRowId: (row) => row.id,
    initialState: { sorting: [{ id: "lastUsed", desc: true }] },
    state: { rowSelection: selection },
    onRowSelectionChange: (change) => onSelectionChange(typeof change === "function" ? change(selection) : change),
  });

  return (
    <div className="hidden rounded-md border md:block">
      <Table>
        <TableHeader>
          {table.getHeaderGroups().map((group) => (
            <TableRow key={group.id}>
              {group.headers.map((header) => (
                <TableHead key={header.id}>
                  {header.isPlaceholder ? null : <table.FlexRender header={header} />}
                </TableHead>
              ))}
            </TableRow>
          ))}
        </TableHeader>
        <TableBody>
          {table.getRowModel().rows.map((row) => (
            <TableRow key={row.id} data-state={row.getIsSelected() ? "selected" : undefined}>
              {row.getAllCells().map((cell) => (
                <TableCell key={cell.id}>
                  <table.FlexRender cell={cell} />
                </TableCell>
              ))}
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </div>
  );
}

/** The library on a phone: a list, newest first, each card with its commands. */
export function CardList({ cards, actions }: { cards: Card[]; actions: CardActions }) {
  const newest = [...cards].sort((a, b) => b.lastUsed - a.lastUsed);
  return (
    <ul className="divide-y rounded-md border md:hidden" aria-label="Cards">
      {newest.map((card) => (
        <li key={card.id} className="flex items-center gap-3 px-3 py-2">
          <Link href={routes.card(card.id)} className="min-w-0 flex-1">
            <span className="block truncate font-medium">{card.name}</span>
            <span className="text-muted-foreground block text-xs">
              <Origin card={card} revision={actions.revision} />
              {size(card.size)} · {when(card.lastUsed)}
            </span>
          </Link>
          <RowActions card={card} {...actions} />
        </li>
      ))}
    </ul>
  );
}
