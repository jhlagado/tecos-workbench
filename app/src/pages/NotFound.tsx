import { Link } from "wouter";

import { useTitle } from "@/shell/Shell";
import { routes } from "@/shell/routes";

export function NotFound({ what = "There is no page at this address." }: { what?: string }) {
  useTitle("Not found");
  return (
    <div className="flex flex-col items-start gap-2 p-6">
      <h1 className="text-xl font-semibold">Not found</h1>
      <p className="text-muted-foreground text-sm">{what}</p>
      <Link href={routes.cards} className="text-sm underline">
        Back to the cards
      </Link>
    </div>
  );
}
