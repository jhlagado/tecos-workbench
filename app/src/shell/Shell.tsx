import { useEffect, type ReactNode } from "react";
import { Link, useLocation, useRoute } from "wouter";
import { ExternalLink, HardDrive, Library, Monitor } from "lucide-react";
import { Toaster } from "sonner";

import {
  Menubar,
  MenubarContent,
  MenubarItem,
  MenubarMenu,
  MenubarSeparator,
  MenubarTrigger,
} from "@/components/ui/menubar";
import { cn } from "@/lib/utils";
import { commandsPending, attempt, chooseImport, ImportChooser, startCard, useMakingStarter } from "@/cards/commands";
import { downloadStarter, exportCard, size, useCard, useStorage } from "@/cards/store";
import { snapshot } from "@/emulator/emulator.mjs";
import { useUpdate } from "./release";
import { toast } from "sonner";
import { useEmulator } from "@/emulator/useEmulator";
import { routes, viewerAddress } from "./routes";
import { NAME } from "@/edition";

// The frame around every page: the menu bar for commands, navigation (a
// sidebar, or a bottom bar on a phone) and the status bar naming the card in
// the emulator and the state of the browser's storage.

type NavItem = { label: string; href: string; icon: ReactNode; current: boolean };

function NavLink({ item, compact }: { item: NavItem; compact?: boolean }) {
  return (
    <Link
      href={item.href}
      aria-current={item.current ? "page" : undefined}
      className={cn(
        "flex items-center gap-2 rounded-md px-3 py-2 text-sm",
        compact && "flex-1 flex-col gap-0.5 px-1 py-1.5 text-xs",
        item.current ? "bg-accent text-accent-foreground font-medium" : "text-muted-foreground hover:bg-accent/50",
      )}
    >
      {item.icon}
      <span className="truncate">{item.label}</span>
    </Link>
  );
}

export function Shell({ children }: { children: ReactNode }) {
  const [location, navigate] = useLocation();
  const [onCard, params] = useRoute<{ id: string }>("/cards/:id");
  const card = useCard(onCard ? params.id : "");
  const storage = useStorage();
  const machine = useEmulator();
  const updated = useUpdate();
  const open = (c: { id: string }) => navigate(routes.card(c.id));
  const makingStarter = useMakingStarter();
  // Export image takes the card shown: on the Emulator page, the one running.
  const exporting = card?.id ?? (location === routes.emulator ? machine.card?.id : undefined);

  const items: NavItem[] = [
    { label: "Cards", href: routes.cards, icon: <Library className="size-4" />, current: location === routes.cards },
    ...(card
      ? [{ label: card.name, href: routes.card(card.id), icon: <HardDrive className="size-4" />, current: true }]
      : []),
    { label: "Emulator", href: routes.emulator, icon: <Monitor className="size-4" />, current: location === routes.emulator },
  ];

  return (
    <div className="flex h-dvh flex-col">
      <header className="flex items-center justify-between border-b bg-background shadow-xs">
        <Menubar className="border-0 shadow-none">
          <MenubarMenu>
            <MenubarTrigger>Card</MenubarTrigger>
            <MenubarContent>
              <MenubarItem disabled={makingStarter} onSelect={() => startCard("starter", open, navigate)}>
                {makingStarter ? "Making starter card…" : "Create starter card"}
              </MenubarItem>
              <MenubarItem onSelect={() => startCard("blank", open, navigate)}>New blank card</MenubarItem>
              <MenubarItem onSelect={chooseImport}>Import image…</MenubarItem>
              <MenubarSeparator />
              <MenubarItem disabled={!exporting} onSelect={() => exporting && attempt("Export", () => exportCard(exporting))}>
                Export image
              </MenubarItem>
              <MenubarItem onSelect={() => attempt("Download starter image", downloadStarter)}>
                Download starter image (.img)
              </MenubarItem>
              <MenubarItem asChild>
                <a href="roms/tecos.rom" download="tecos.bin">Download Tecos ROM (.bin)</a>
              </MenubarItem>
              <MenubarItem asChild>
                <a href="roms/tecos.hex" download="tecos.hex">Download Tecos ROM (Intel HEX)</a>
              </MenubarItem>
            </MenubarContent>
          </MenubarMenu>
          <MenubarMenu>
            <MenubarTrigger>View</MenubarTrigger>
            <MenubarContent>
              <MenubarItem onSelect={() => navigate(routes.cards)}>Cards</MenubarItem>
              <MenubarItem onSelect={() => navigate(routes.emulator)}>Emulator</MenubarItem>
              <MenubarSeparator />
              <MenubarItem onSelect={() => window.open(viewerAddress, "_blank", "noopener")}>
                Open the Viewer
              </MenubarItem>
              <MenubarItem onSelect={() => window.open("FONT-NOTICES.txt", "_blank", "noopener")}>Font notices</MenubarItem>
            </MenubarContent>
          </MenubarMenu>
        </Menubar>
        <a
          href="https://tec-os.org/"
          target="_blank"
          rel="noopener noreferrer"
          className="flex items-center gap-1 px-3 py-2 text-sm font-medium hover:underline"
        >
          Tecos books
          <ExternalLink className="size-4" aria-hidden />
          <span className="sr-only"> (opens in a new tab)</span>
        </a>
      </header>

      {updated && (
        <div role="status" className="border-b bg-muted px-3 py-1 text-sm">
          Workbench update available.{" "}
          {machine.power !== "off" ? "Save your work and power off the emulator to refresh." : (
            <button className="cursor-pointer underline" disabled={makingStarter} onClick={() => {
              if (snapshot().power !== "off" || commandsPending()) {
                toast.info("Finish the current operation and power off before refreshing.");
                return;
              }
              if (window.confirm("Refresh Workbench now? Save any unfinished work first.")) window.location.reload();
            }}>Refresh Workbench</button>
          )}
        </div>
      )}

      {makingStarter && (
        <div
          role="status"
          data-testid="making-starter"
          className="flex items-center gap-3 border-b bg-emerald-50 px-4 py-2 text-sm text-emerald-900 dark:bg-emerald-950 dark:text-emerald-100"
        >
          <span className="size-3 animate-spin rounded-full border-2 border-current border-t-transparent" aria-hidden />
          <span>Making your starter card. It starts in the Emulator when it is ready.</span>
          {location !== routes.emulator && (
            <Link href={routes.emulator} className="font-medium underline">
              Go to the Emulator
            </Link>
          )}
        </div>
      )}

      <div className="flex min-h-0 flex-1">
        <nav aria-label="Pages" className="hidden w-52 shrink-0 flex-col gap-1 border-r p-2 md:flex">
          {items.map((item) => (
            <NavLink key={item.href} item={item} />
          ))}
        </nav>
        <main className="min-w-0 flex-1 overflow-auto">{children}</main>
      </div>

      <nav aria-label="Pages" className="flex border-t p-1 md:hidden">
        {items.map((item) => (
          <NavLink key={item.href} item={item} compact />
        ))}
      </nav>

      <footer className="text-muted-foreground flex justify-between gap-4 border-t px-3 py-1 text-xs">
        <span data-testid="emulator-card">
          Emulator:{" "}
          {machine.card
            ? `${machine.card.name}, ${machine.power === "starting" ? "starting" : machine.running ? "running" : "paused"}`
            : machine.power === "starting"
              ? "starting"
              : "no card"}
        </span>
        <span data-testid="storage-state">
          Storage: {storage.kept}
          {storage.used !== null && ` · ${size(storage.used)} used`}
        </span>
      </footer>
      <ImportChooser />
      <Toaster theme="system" position="bottom-right" richColors closeButton />
    </div>
  );
}

// Sets the browser tab's title for the page being shown.
export function useTitle(title: string) {
  useEffect(() => {
    document.title = `${title} · ${NAME}`;
  }, [title]);
}
