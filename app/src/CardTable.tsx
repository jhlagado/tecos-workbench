import { useEffect } from "react";
import { ArrowUpDown } from "lucide-react";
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
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";

export type CardRow = { id: string; name: string; size: number; lastUsed: string };

// shadcn/ui's data table pattern on TanStack Table 9: features, columns and
// helpers live at module scope so the row models stay stable between renders.
const features = tableFeatures({
  rowSortingFeature,
  rowSelectionFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { alphanumeric: sortFn_alphanumeric },
});
const helper = createColumnHelper<typeof features, CardRow>();

const mib = (bytes: number) => `${(bytes / 1_048_576).toFixed(0)} MiB`;

const columns = helper.columns([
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
    header: ({ column }) => (
      <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === "asc")}>
        Name <ArrowUpDown />
      </Button>
    ),
    sortFn: "alphanumeric",
  }),
  helper.accessor("size", {
    header: ({ column }) => (
      <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === "asc")}>
        Size <ArrowUpDown />
      </Button>
    ),
    cell: ({ getValue }) => mib(getValue()),
  }),
  helper.accessor("lastUsed", { header: "Last used" }),
]);

export function CardTable({
  cards,
  onSelectionChange,
}: {
  cards: CardRow[];
  onSelectionChange: (ids: string[]) => void;
}) {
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
