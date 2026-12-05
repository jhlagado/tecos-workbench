import { useEffect, useMemo } from "react";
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
import { mib, type Card } from "@/cards/store";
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
  import: "An imported file",
  hardware: "Read from a card",
  copy: "A copy",
};

type Sortable = { toggleSorting: (desc: boolean) => void; getIsSorted: () => false | "asc" | "desc" };

function SortHeader({ label, column }: { label: string; column: Sortable }) {
  return (
    <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === "asc")}>
      {label} <ArrowUpDown />
    </Button>
  );
}

function RowActions({ card, onRename }: { card: Card; onRename: (card: Card) => void }) {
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
        <DropdownMenuItem onSelect={() => navigate(routes.emulator)}>Run in emulator</DropdownMenuItem>
        <DropdownMenuItem onSelect={() => onRename(card)}>Rename…</DropdownMenuItem>
        <DropdownMenuItem disabled>Duplicate</DropdownMenuItem>
        <DropdownMenuItem disabled>Export image</DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuItem variant="destructive" disabled>
          Delete
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

function makeColumns(onRename: (card: Card) => void) {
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
      cell: ({ getValue }) => mib(getValue()),
    }),
    helper.accessor("lastUsed", { header: "Last used" }),
    helper.accessor("origin", { header: "Came from", cell: ({ getValue }) => origins[getValue()] }),
    helper.display({ id: "actions", cell: ({ row }) => <RowActions card={row.original} onRename={onRename} /> }),
  ]);
}

export function CardTable({
  cards,
  onRename,
  onSelectionChange,
}: {
  cards: Card[];
  onRename: (card: Card) => void;
  onSelectionChange: (ids: string[]) => void;
}) {
  const columns = useMemo(() => makeColumns(onRename), [onRename]);
  const table = useTable({ features, columns, data: cards, getRowId: (row) => row.id });
  const selected = table.getSelectedRowIds().join(",");

  useEffect(() => {
    onSelectionChange(selected ? selected.split(",") : []);
  }, [selected]);

  return (
    <div className="rounded-md border">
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
