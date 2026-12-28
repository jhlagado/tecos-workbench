import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { Link } from "wouter";
import { ChevronDown, Info } from "lucide-react";

import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { attempt } from "@/cards/commands";
import { exportCard, useCards } from "@/cards/store";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import * as emulator from "@/emulator/emulator.mjs";
import { useEmulator } from "@/emulator/useEmulator";
import { useTitle } from "@/shell/Shell";
import { routes } from "@/shell/routes";
import { LIBRARY } from "@/edition";
import "@/emulator/emulator.css";


/**
 * The three displays, made once: the LCD heads the right column, and the
 * GLCD and the VDP change places in the left. A canvas keeps its context and
 * drawing when it moves, so none is rebuilt.
 */
function makeDisplays() {
  const vdp = document.createElement("canvas");
  Object.assign(vdp, { className: "screen", width: 1024, height: 768 });
  vdp.dataset.testid = "vdp";
  vdp.setAttribute("aria-label", "VDP screen");
  const glcdFrame = document.createElement("div");
  glcdFrame.className = "glcd-frame";
  const glcd = glcdFrame.appendChild(document.createElement("canvas"));
  Object.assign(glcd, { className: "glcd", width: 1024, height: 512 });
  glcd.dataset.testid = "glcd";
  glcd.setAttribute("aria-label", "128 by 64 GLCD");
  const lcd = document.createElement("canvas");
  Object.assign(lcd, { className: "lcd", width: 240, height: 72 });
  lcd.dataset.testid = "lcd";
  lcd.setAttribute("role", "img");
  lcd.setAttribute("aria-label", "20 by 4 LCD");
  return { vdp, glcd, glcdFrame, lcd };
}

type Display = "glcd" | "vdp";
type Pane = "lcd" | "glcd" | "vdp" | "panel" | "serial";

/** Which panes are open, as the last visit left them. */
function readPanes(): Record<Pane, boolean> {
  const panes: Record<Pane, boolean> = { lcd: true, glcd: false, vdp: false, panel: false, serial: false };
  try {
    const saved = JSON.parse(localStorage.getItem(PANES_KEY) ?? "null");
    if (saved && typeof saved === "object")
      for (const id of Object.keys(panes) as Pane[]) if (typeof saved[id] === "boolean") panes[id] = saved[id];
  } catch {
    // No storage: the first visit's panes.
  }
  return panes;
}

/**
 * A pane of the Emulator page, folding under a header that says whether the
 * console is on it. The GLCD's and the VDP's fold on any screen; the others
 * on a phone only, and on a wide screen are always open, with no header.
 */
function PaneBox(props: {
  id: Pane;
  label: string;
  open: boolean;
  onToggle: () => void;
  console: boolean;
  everywhere?: boolean;
  className?: string;
  children: ReactNode;
}) {
  return (
    <section className={props.className} data-pane={props.id} aria-label={props.label}>
      <button
        type="button"
        tabIndex={-1}
        className={`flex w-full items-center justify-between rounded-md border px-3 py-2 text-sm font-medium ${props.everywhere ? "" : "lg:hidden"}`}
        aria-expanded={props.open}
        onClick={props.onToggle}
      >
        <span className="flex items-center gap-2">
          {props.label}
          {props.console && (
            <span className="rounded-full bg-emerald-600 px-2 text-xs font-normal text-white">console</span>
          )}
        </span>
        <ChevronDown className={`size-4 transition-transform ${props.open ? "rotate-180" : ""}`} />
      </button>
      <div
        className={
          props.open ? (props.everywhere ? "mt-2" : "max-lg:mt-2") : props.everywhere ? "hidden" : "max-lg:hidden"
        }
      >
        {props.children}
      </div>
    </section>
  );
}
const ORDER_KEY = `${LIBRARY}.displayOrder`;
const HINT_KEY = `${LIBRARY}.hinted`;
const PANES_KEY = `${LIBRARY}.panes`;

/** The GLCD and the VDP, most recently used first, with SHOWN moved to the front and remembered. */
function displayOrder(shown: Display | null): Display[] {
  let order: Display[] = ["glcd", "vdp"];
  try {
    const saved = JSON.parse(localStorage.getItem(ORDER_KEY) ?? "null");
    if (Array.isArray(saved) && saved.length === 2 && order.every((d) => saved.includes(d))) order = saved;
  } catch {
    // No storage: the default order.
  }
  if (shown && order[0] !== shown) {
    order = [shown, ...order.filter((d) => d !== shown)];
    try {
      localStorage.setItem(ORDER_KEY, JSON.stringify(order));
    } catch {
      // The order lasts as long as the page.
    }
  }
  return order;
}

/**
 * Asked when Change card or Power off left CARD in because its changes aren't
 * saved: export it first, keep it in, or let it go without them.
 */
function UnsavedDialog({ card, why }: { card: { id: string; name: string }; why: string }) {
  return (
    <Dialog open onOpenChange={(next) => !next && emulator.keepCard()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{card.name} isn't saved</DialogTitle>
          <DialogDescription>{why}</DialogDescription>
        </DialogHeader>
        <p className="text-sm">
          Export image saves the card as it is now to a file. Discard unsaved changes lets the card go without the
          changes made since its last save, which are lost: the library keeps the card as it was then.
        </p>
        <DialogFooter>
          <Button variant="outline" onClick={() => void attempt("Export", () => exportCard(card.id))}>
            Export image
          </Button>
          <DialogClose asChild>
            <Button variant="outline">Keep it in</Button>
          </DialogClose>
          <Button variant="destructive" onClick={() => void emulator.discardUnsaved()}>
            Discard unsaved changes
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

const COMMANDER_KEYS = [
  ["F1", "Help"], ["F2", "Rename"], ["F3", "View"], ["F4", "Edit"],
  ["F5", "Copy"], ["F6", "Move"], ["F7", "Volumes"], ["F8", "Delete"],
  ["F10", "Quit"], [" ", "Mark", "Space"], ["Enter", "Command", "Ctrl+Enter"],
  ["F3", "View by name", "Ctrl+F3"], ["F4", "Edit by name", "Ctrl+F4"],
  ["F5", "Copy as", "Ctrl+F5"], ["F6", "Move as", "Ctrl+F6"],
] as const;

// The TEC-1G running Tecos: its screens, front panel and serial console, and
// the controls the Viewer has. The machine lives in emulator.mjs and keeps
// running when this page isn't shown; the page attaches its elements to it.
export function EmulatorPage() {
  useTitle("Emulator");
  const machine = useRef<HTMLDivElement>(null);
  const [displays] = useState(makeDisplays);
  const lcdSpot = useRef<HTMLDivElement>(null);
  const glcdSpot = useRef<HTMLDivElement>(null);
  const vdpSpot = useRef<HTMLDivElement>(null);
  const el = {
    digits: useRef<HTMLDivElement>(null),
    leds: useRef<HTMLDivElement>(null),
    latch: useRef<HTMLDivElement>(null),
    serial: useRef<HTMLPreElement>(null),
    phonekeys: useRef<HTMLTextAreaElement>(null),
    touchkeys: useRef<HTMLDivElement>(null),
  };
  const now = useEmulator();
  const systemOnC = now.drives.some((d) => d.drive === "C" && d.label === "SYSTEM");
  const liveStart = systemOnC
    ? <>Type <code>CD A:ASM</code>, then <code>LIVE HELLO</code></>
    : <>On A:SYSTEM type <code>LIVE HELLO</code></>;
  const cards = useCards();
  const [keys, setKeys] = useState(true);
  const commanderTouch = useRef(false);
  // A first visit's one hint, gone at the first key the TEC-1G gets.
  const [hint, setHint] = useState(() => {
    try {
      return !localStorage.getItem(HINT_KEY);
    } catch {
      return false;
    }
  });
  const dropHint = () => {
    setHint(false);
    try {
      localStorage.setItem(HINT_KEY, "1");
    } catch {
      // The hint comes back next visit.
    }
  };

  // Each display in its own pane, placed once. The LCD heads the right
  // column. The GLCD and the VDP share the left, most recently used on top:
  // the console's, when it is on one of them.
  useLayoutEffect(() => {
    lcdSpot.current!.replaceChildren(displays.lcd);
    glcdSpot.current!.replaceChildren(displays.glcdFrame);
    vdpSpot.current!.replaceChildren(displays.vdp);
  }, []);
  const [order, setOrder] = useState(() => displayOrder(null));
  // The panes fold: the LCD and the console's pane start open, a pane opens
  // when the console moves to it, and each stays as it was left.
  const [open, setOpen] = useState(readPanes);
  useEffect(() => {
    try {
      localStorage.setItem(PANES_KEY, JSON.stringify(open));
    } catch {
      // The panes are as left until the page goes.
    }
  }, [open]);
  useEffect(() => {
    const shown = now.console === "vdp" || now.console === "glcd" ? now.console : null;
    setOrder(displayOrder(shown));
    const pane =
      now.console === "vdp" || now.console === "glcd" || now.console === "lcd"
        ? now.console
        : now.console === "serial"
          ? "serial"
          : null;
    if (pane) setOpen((o) => (o[pane] ? o : { ...o, [pane]: true }));
  }, [now.console]);
  const toggle = (pane: Pane) => setOpen((o) => ({ ...o, [pane]: !o[pane] }));
  const pane = (id: Pane, label: string) => ({
    id,
    label,
    open: open[id],
    onToggle: () => toggle(id),
    console: now.console === id,
  });

  useEffect(() => {
    emulator.attach({
      machine: machine.current!,
      vdp: displays.vdp,
      lcd: displays.lcd,
      glcd: displays.glcd,
      digits: el.digits.current!,
      leds: el.leds.current!,
      latch: el.latch.current!,
      serial: el.serial.current!,
      phonekeys: el.phonekeys.current!,
      touchkeys: el.touchkeys.current!,
    });
    // Keys go to the TEC-1G while the machine has focus; the chip says where they go.
    const follow = () => setKeys(emulator.machineHasKeys());
    const left = () => setTimeout(follow);
    document.addEventListener("focusin", follow);
    document.addEventListener("focusout", left);
    (document.activeElement as HTMLElement | null)?.blur?.();
    follow();
    return () => {
      document.removeEventListener("focusin", follow);
      document.removeEventListener("focusout", left);
      emulator.detach();
    };
  }, []);

  const power = now.power === "on";
  // After a control has been used the keys go back to the TEC-1G, so typing
  // reaches the machine without a click on its screen first.
  const giveKeys = () => machine.current?.focus({ preventScroll: true });
  return (
    <div className="tec1g flex min-h-full flex-col">
      <h1 className="sr-only">Emulator</h1>
      <div className="flex items-center gap-2 overflow-x-auto border-b px-4 py-2 *:shrink-0 lg:flex-wrap">
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <Button variant="outline" size="sm" aria-label="Change card">
              {now.card ? now.card.name : now.power === "starting" ? "Starting…" : "No card"} <ChevronDown />
            </Button>
          </DropdownMenuTrigger>
          <DropdownMenuContent
            align="start"
            onCloseAutoFocus={(e) => {
              e.preventDefault();
              giveKeys();
            }}
          >
            <DropdownMenuLabel>Change card</DropdownMenuLabel>
            {cards.map((card) => (
              <DropdownMenuItem
                key={card.id}
                disabled={card.id === now.card?.id}
                onSelect={() => emulator.insert(card.id)}
              >
                {card.name}
              </DropdownMenuItem>
            ))}
            <DropdownMenuSeparator />
            <DropdownMenuItem disabled={!now.card} onSelect={() => emulator.powerOff()}>
              Power off and take the card out
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
        {now.card && (
          <Link
            href={routes.card(now.card.id)}
            className="text-muted-foreground text-sm hover:underline max-sm:hidden"
            data-testid="drives"
            title={now.drives.map((d) => `${d.drive}: ${d.label}`).join("  ")}
          >
            Files
          </Link>
        )}
        {now.card && <RomControl key={now.card.id} card={now.card} active={now.customRom} />}
        <span className="mx-1 h-5 border-l max-sm:hidden" />
        <Button
          variant="outline"
          size="sm"
          disabled={!power}
          title="Keeps RAM and the card"
          onClick={() => {
            emulator.reset();
            giveKeys();
          }}
        >
          Reset
        </Button>
        <Button
          variant="outline"
          size="sm"
          disabled={!now.card}
          title="Clears RAM, keeps the card"
          onClick={() => {
            emulator.powerCycle();
            giveKeys();
          }}
        >
          Power cycle
        </Button>
        <Button
          variant="outline"
          size="sm"
          disabled={!power}
          data-testid="pause"
          onClick={() => {
            emulator.setRunning(!now.running);
            giveKeys();
          }}
        >
          {now.running ? "Pause" : "Run"}
        </Button>
        <span
          className="text-muted-foreground text-sm tabular-nums max-sm:hidden"
          data-testid="speed"
          data-window={now.speedWindow}
        >
          {!power ? "" : now.running ? (now.mhz ? `${now.mhz} MHz` : "") : "paused"}
        </span>
        <div className="ml-auto flex items-center gap-2">
          {now.card && (
            <span
              className={`text-xs ${now.saveFailure ? "text-destructive" : "text-muted-foreground"}`}
              data-testid="saving"
              role="status"
              aria-live="polite"
            >
              {now.saving}
            </span>
          )}
          <span
            className={`rounded-full border px-2 py-0.5 text-xs max-sm:hidden ${keys ? "border-emerald-600 text-emerald-700 dark:text-emerald-400" : "text-muted-foreground"}`}
            data-testid="keys"
            title="Click a display to type on the TEC-1G"
          >
            Keys: {keys ? "TEC-1G" : "page"}
          </span>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button variant="ghost" size="sm" aria-label="About the emulator" data-testid="help">
                <Info />LIVE keys
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent
              align="end"
              className="w-80 p-3 text-sm"
              onCloseAutoFocus={(e) => {
                e.preventDefault();
                giveKeys();
              }}
            >
              <ul className="flex flex-col gap-2">
                <li>{liveStart} and watch the LCD. Allow about 20 seconds.
                  Press E to edit. Use Up or Down to commit a change, Esc to return to Debug and S to save.
                  Wait for “Project saved”. Keep HELLO.COM and HELLO.TBG together.
                  <code>LIVEX HELLO</code> writes HELLO.ASM.</li>
                <li>Rebuild older projects from source with <code>TAS</code> for TBG4.</li>
                <li><strong>Debug &gt;</strong> · Tab changes view. Space sets a breakpoint. F7 steps over calls. F8 steps into them. F10 restarts. P follows the PC. F5 runs to the selection or continues.</li>
                <li><strong>Edit</strong> · Tab and Shift+Tab cycle completions. Ctrl+L toggles addresses. Ctrl+F opens Find.</li>
                <li><strong>Debug</strong> · C opens Code, N Names, M Memory and T Text. F opens Find. Use Up and Down to choose a match, Enter to go there or Esc to cancel. F1 opens help.</li>
                <li>Power on keeps the programs on your card. Create a new starter card to try the current release.</li>
                <li>Click a display, then type. On a phone, tap it.</li>
                <li>
                  <code>CON LCD</code>, <code>CON GLCD</code> and <code>CON VDP</code> move the console.{" "}
                  <code>CON TTY</code> moves it to serial.
                </li>
                <li>The card is saved in this browser. Export image keeps a copy.</li>
                <li>
                  New cards start <code>SHELL.COM</code>. Try <code>DIR /W</code> to list files. <code>EXIT</code> leaves the shell. Type <code>SHELL.COM</code> to return.
                  Use <code>CD A:ASM</code> for assembly examples and <code>CD A:BASIC</code> for BASIC.{" "}
                  {systemOnC ? <>Tools stay on C:SYSTEM. <code>CD A:WORK</code> returns to WORK.</> : <>Use <code>CD A:SYSTEM</code> to return.</>}
                </li>
              </ul>
            </DropdownMenuContent>
          </DropdownMenu>
        </div>
      </div>

      {(now.problem || now.saveFailure) && (
        <p role="alert" className="text-destructive px-4 pt-3 text-sm">
          {now.problem ?? now.saveFailure}
        </p>
      )}
      {now.refused && now.card && (
        <UnsavedDialog card={now.card} why={now.refused} />
      )}
      {!now.card && now.power === "off" && (
        <div className="flex items-center gap-2 px-4 pt-3 text-sm">
          <span className="text-muted-foreground">No card in the emulator.</span>
          <Button size="sm" onClick={() => emulator.insert()}>
            Put in the card used last
          </Button>
        </div>
      )}

      <div
        ref={machine}
        tabIndex={-1}
        className="flex flex-col gap-3 p-4 outline-none lg:grid lg:grid-cols-[3fr_2fr] lg:items-start lg:gap-4"
        data-console={now.console}
        onKeyDownCapture={hint ? dropHint : undefined}
      >
        {/* The left column: the GLCD and the VDP. On a phone the columns open into one, the LCD first. */}
        <div className="contents lg:flex lg:flex-col lg:gap-3">
          <div
            ref={el.touchkeys}
            data-testid="touchkeys"
            className="touchkeys order-0"
            role="toolbar"
            aria-label="Keys a phone keyboard lacks"
          >
            {[
              ["F1"], ["F2"], ["F3"], ["F4"], ["F5"], ["Escape", "Esc"],
              ["F6"], ["F7"], ["F8"], ["F9"], ["F10"], ["Tab"],
              ["Control", "Ctrl"], ["Shift"], ["Home"], ["End"], ["PageUp", "PgUp"], ["PageDown", "PgDn"],
              ["ArrowLeft", "←", "Left"], ["ArrowUp", "↑", "Up"], ["ArrowDown", "↓", "Down"], ["ArrowRight", "→", "Right"], [" ", "Space"], ["Enter"],
            ].map(([key, label, name]) => (
              <button key={key} type="button" tabIndex={-1} data-key={key} aria-label={name}
                aria-pressed={key === "Control" || key === "Shift" ? false : undefined}>
                {label ?? key}
              </button>
            ))}
          </div>
          {order.map((d, i) => (
            <PaneBox
              key={d}
              {...(d === "glcd" ? pane("glcd", "GLCD") : pane("vdp", "VDP"))}
              className={i === 0 ? "order-2" : "order-3"}
              everywhere
            >
              <div ref={d === "glcd" ? glcdSpot : vdpSpot} data-testid={`${d}-spot`} />
            </PaneBox>
          ))}
        </div>

        <div className="contents lg:flex lg:flex-col lg:gap-4">
          <PaneBox {...pane("lcd", "LCD")} className="order-1">
            <div className="board flex flex-col gap-3 rounded-lg p-3">
              {now.reader && (
                <p role="status" className="rounded bg-white/90 px-2 py-1 text-sm text-black">
                  Waiting for serial input. Type in Serial or press Enter on the display to send a carriage return.
                </p>
              )}
              {hint && power && (
                <p data-testid="hint" className="rounded bg-white/90 px-2 py-1 text-sm text-black">
                  {liveStart} and press Enter. Watch the LCD. E edits, Esc returns to Debug and S saves both files.
                </p>
              )}
              <div ref={lcdSpot} data-testid="lcd-spot" />
            </div>
            {power && (
              <details className="mt-2 rounded-md border text-sm">
                <summary className="cursor-pointer px-3 py-2 font-medium">Commander keys</summary>
                <div
                  className="grid grid-cols-2 gap-1 p-2 pt-0 sm:grid-cols-3"
                  role="group"
                  aria-label="Commander key strip"
                  onPointerDown={(e) => { commanderTouch.current = e.pointerType === "touch"; }}
                  onMouseDown={(e) => e.preventDefault()}
                >
                  {COMMANDER_KEYS.map(([key, label, face = key]) => (
                    <Button
                      key={face}
                      type="button"
                      variant="outline"
                      size="sm"
                      className="h-auto min-h-10 min-w-0 flex-wrap justify-start gap-1 px-2"
                      aria-label={`${face} ${label}`}
                      onClick={(e) => {
                        const pointer = e.detail > 0;
                        const touch = pointer && commanderTouch.current;
                        const textEntry = touch && ["F2", "F3", "F4", "F5", "F6", "F8", "Enter"].includes(key);
                        emulator.commanderKey(face.startsWith("Ctrl+") ? face : key, key.startsWith("F") && e.ctrlKey, textEntry, e.shiftKey);
                        if (pointer && !touch) giveKeys();
                      }}
                    >
                      <kbd className="rounded border bg-muted px-1 font-mono text-[10px] text-muted-foreground">{face}</kbd>
                      <span>{label}</span>
                    </Button>
                  ))}
                </div>
                <p className="px-3 pb-3 text-sm text-muted-foreground">
                  Ctrl fills in the selected filename. Use Shift instead with F3, F4, F5 or F6 to start with a blank name.
                </p>
              </details>
            )}
          </PaneBox>
          <PaneBox {...pane("panel", "Front panel")} className="order-4">
            <section className="board flex flex-col gap-3 rounded-lg p-3" aria-label="TEC-1G front panel">
              <div ref={el.digits} className="digits" />
              <div ref={el.leds} className="leds self-start" aria-label="8 by 8 RGB LEDs" />
              <div ref={el.latch} className="latch" />
            </section>
          </PaneBox>
          <PaneBox {...pane("serial", "Serial")} className="order-5">
            <h2 className="mb-1 hidden text-sm font-medium lg:block">Serial</h2>
            <pre
              ref={el.serial}
              data-testid="serial"
              className="serial"
              tabIndex={0}
              aria-label="Serial terminal: click to type"
            />
          </PaneBox>
        </div>
      </div>
      <textarea
        ref={el.phonekeys}
        className="phonekeys"
        rows={1}
        tabIndex={-1}
        aria-label="Keyboard for the TEC-1G"
        autoComplete="off"
        autoCorrect="off"
        autoCapitalize="off"
        spellcheck={false}
        enterkeyhint="enter"
      />
    </div>
  );
}

function RomControl({ card, active }: { card: { id: string; name: string }; active: string | null }) {
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const change = async (action: () => Promise<void>) => {
    setError("");
    setBusy(true);
    try {
      await action();
      setOpen(false);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setBusy(false);
    }
  };
  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <Button variant="outline" size="sm" onClick={() => { setError(""); setOpen(true); }}>
        <span className="max-w-48 truncate">{active ? `ROM: ${active}` : "Load ROM…"}</span>
      </Button>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Try a Tecos ROM</DialogTitle>
          <DialogDescription>
            Finish saving your work first. Booting clears RAM and runs the ROM on a new copy of {card.name}.
            The copy stays in Cards. Changing cards or reloading the page restores the supplied ROM.
          </DialogDescription>
        </DialogHeader>
        <p className="text-sm">Run BUILD on TECOS-SRC, then return to the prompt and boot the result here.</p>
        <Button disabled={busy} onClick={() => change(() => emulator.bootRom(card.id))}>
          Boot TECOS.ROM from card
        </Button>
        <label className="grid gap-2 text-sm">
          Or choose a 16 KiB Tecos ROM on this device
          <input type="file" accept=".bin,.rom" disabled={busy} className="file:mr-3 file:rounded-md file:border file:px-3 file:py-2"
            onChange={(event) => {
              const file = event.currentTarget.files?.[0];
              event.currentTarget.value = "";
              if (file) void change(() => emulator.bootRom(card.id, file));
            }} />
        </label>
        {active && (
          <Button variant="outline" disabled={busy} onClick={() => change(emulator.restoreRom)}>
            Restart this card with the supplied ROM
          </Button>
        )}
        {error && <p role="alert" className="text-destructive text-sm">{error}</p>}
      </DialogContent>
    </Dialog>
  );
}
