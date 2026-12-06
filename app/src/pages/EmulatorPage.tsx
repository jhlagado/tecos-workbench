import { useEffect, useLayoutEffect, useRef, useState } from "react";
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
import { useCards } from "@/cards/store";
import * as emulator from "@/emulator/emulator.mjs";
import { useEmulator } from "@/emulator/useEmulator";
import { useTitle } from "@/shell/Shell";
import { routes } from "@/shell/routes";
import { LIBRARY } from "@/edition";
import "@/emulator/emulator.css";

const select = "border-input bg-background h-8 rounded-md border px-2 text-sm";

/**
 * The three displays, made once and moved between the main spot and the side
 * spot as Tecos's console moves: a canvas keeps its context and drawing when
 * it moves, so none is rebuilt.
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

type Display = "lcd" | "glcd" | "vdp";
const ORDER_KEY = `${LIBRARY}.displayOrder`;

/** The displays, most recently used first, with SHOWN moved to the front and remembered. */
function displayOrder(shown: Display | null): Display[] {
  let order: Display[] = ["lcd", "glcd", "vdp"];
  try {
    const saved = JSON.parse(localStorage.getItem(ORDER_KEY) ?? "null");
    if (
      Array.isArray(saved) &&
      saved.length === 3 &&
      order.every((d) => saved.includes(d))
    )
      order = saved;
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

// The TEC-1G running Tecos: its screens, front panel and serial console, and
// the controls the Viewer has. The machine lives in emulator.mjs and keeps
// running when this page isn't shown; the page attaches its elements to it.
export function EmulatorPage() {
  useTitle("Emulator");
  const machine = useRef<HTMLDivElement>(null);
  const [displays] = useState(makeDisplays);
  const mainSpot = useRef<HTMLDivElement>(null);
  const sideSpot = useRef<HTMLDivElement>(null);
  const el = {
    digits: useRef<HTMLDivElement>(null),
    leds: useRef<HTMLDivElement>(null),
    latch: useRef<HTMLDivElement>(null),
    serial: useRef<HTMLPreElement>(null),
    phonekeys: useRef<HTMLTextAreaElement>(null),
    touchkeys: useRef<HTMLDivElement>(null),
  };
  const now = useEmulator();
  const cards = useCards();
  const [keys, setKeys] = useState(true);

  // The displays, most recently used first: the console's on top, at full
  // width, the others under it. The serial console leaves the order as it was.
  useLayoutEffect(() => {
    const shown =
      now.console === "vdp" || now.console === "glcd" || now.console === "lcd"
        ? now.console
        : null;
    const order = displayOrder(shown);
    const { lcd, glcdFrame, vdp } = displays;
    const of = { lcd, glcd: glcdFrame, vdp };
    mainSpot.current!.replaceChildren(of[order[0]]);
    sideSpot.current!.replaceChildren(...order.slice(1).map((d) => of[d]));
  }, [now.console]);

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
      <div className="flex flex-wrap items-center gap-2 border-b px-4 py-2">
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <Button variant="outline" size="sm" aria-label="Change card">
              {now.card
                ? now.card.name
                : now.power === "starting"
                  ? "Starting…"
                  : "No card"}{" "}
              <ChevronDown />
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
            <DropdownMenuItem
              disabled={!now.card}
              onSelect={() => emulator.powerOff()}
            >
              Power off and take the card out
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
        {now.card && (
          <Link
            href={routes.card(now.card.id)}
            className="text-muted-foreground text-sm hover:underline"
            data-testid="drives"
            title={now.drives.map((d) => `${d.drive}: ${d.label}`).join("  ")}
          >
            Files
          </Link>
        )}
        <span className="mx-1 h-5 border-l" />
        <label className="flex items-center gap-1 text-sm">
          Columns
          <select
            className={select}
            value={now.width}
            disabled={!power}
            onChange={(e) => {
              emulator.setWidth(e.currentTarget.value as "32" | "40" | "80");
              giveKeys();
            }}
          >
            <option value="80">80</option>
            <option value="40">40</option>
            <option value="32">32</option>
          </select>
        </label>
        <label className="flex items-center gap-1 text-sm">
          Starts on
          <select
            className={select}
            value={now.display}
            disabled={!power}
            title="Restarts the machine on this display"
            onChange={(e) => {
              emulator.setDisplay(
                e.currentTarget.value as "lcd" | "glcd" | "vdp",
              );
              giveKeys();
            }}
          >
            <option value="lcd">LCD</option>
            <option value="glcd">GLCD</option>
            <option value="vdp">VDP</option>
          </select>
        </label>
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
          className="text-muted-foreground text-sm tabular-nums"
          data-testid="speed"
          data-window={now.speedWindow}
        >
          {!power
            ? ""
            : now.running
              ? now.mhz
                ? `${now.mhz} MHz`
                : ""
              : "paused"}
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
            className={`rounded-full border px-2 py-0.5 text-xs ${keys ? "border-emerald-600 text-emerald-700 dark:text-emerald-400" : "text-muted-foreground"}`}
            data-testid="keys"
            title="Click a display to type on the TEC-1G"
          >
            Keys: {keys ? "TEC-1G" : "page"}
          </span>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button
                variant="ghost"
                size="sm"
                aria-label="About the emulator"
                data-testid="help"
              >
                <Info />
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
                <li>Click a display, then type. On a phone, tap it.</li>
                <li>
                  <code>CON LCD</code>, <code>CON GLCD</code> and{" "}
                  <code>CON VDP</code> move the console; it goes to the top.{" "}
                  <code>CON TTY</code> moves it to serial.
                </li>
                <li>
                  The card is saved in this browser. Export image keeps a copy.
                </li>
                <li>
                  Shell gone? <code>CD A:SYSTEM</code>, <code>USER 0</code>,{" "}
                  <code>SHELL.SVC</code>, or Power cycle.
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
      {!now.card && now.power === "off" && (
        <div className="flex items-center gap-2 px-4 pt-3 text-sm">
          <span className="text-muted-foreground">
            No card in the emulator.
          </span>
          <Button size="sm" onClick={() => emulator.insert()}>
            Put in the card used last
          </Button>
        </div>
      )}

      <div
        ref={machine}
        tabIndex={-1}
        className="grid gap-4 p-4 outline-none lg:grid-cols-[3fr_2fr]"
        data-console={now.console}
      >
        <section className="displays flex flex-col gap-3" aria-label="Displays">
          {/* The main spot: the display Tecos's console is on. */}
          <div ref={mainSpot} data-testid="main-spot" />
          <div
            ref={el.touchkeys}
            data-testid="touchkeys"
            className="touchkeys"
            role="toolbar"
            aria-label="Keys a phone keyboard lacks"
          >
            <button
              type="button"
              tabIndex={-1}
              data-key="Control"
              aria-pressed="false"
            >
              Ctrl
            </button>
            <button type="button" tabIndex={-1} data-key="Escape">
              Esc
            </button>
            <button type="button" tabIndex={-1} data-key="Tab">
              Tab
            </button>
            <button
              type="button"
              tabIndex={-1}
              data-key="ArrowLeft"
              aria-label="Left"
            >
              ←
            </button>
            <button
              type="button"
              tabIndex={-1}
              data-key="ArrowUp"
              aria-label="Up"
            >
              ↑
            </button>
            <button
              type="button"
              tabIndex={-1}
              data-key="ArrowDown"
              aria-label="Down"
            >
              ↓
            </button>
            <button
              type="button"
              tabIndex={-1}
              data-key="ArrowRight"
              aria-label="Right"
            >
              →
            </button>
          </div>
          {/* The side spot: the other displays, most recently used first. */}
          <div
            ref={sideSpot}
            data-testid="side-spot"
            className="grid grid-cols-2 items-start gap-3"
          />
        </section>

        <div className="flex flex-col gap-4">
          <section
            className="board flex flex-col gap-3 rounded-lg p-3"
            aria-label="TEC-1G front panel"
          >
            <div ref={el.digits} className="digits" />
            <div
              ref={el.leds}
              className="leds self-start"
              aria-label="8 by 8 RGB LEDs"
            />
            <div ref={el.latch} className="latch" />
          </section>

          <section aria-label="Serial console">
            <h2 className="mb-1 text-sm font-medium">Serial</h2>
            <pre
              ref={el.serial}
              data-testid="serial"
              className="serial"
              tabIndex={0}
              aria-label="Serial terminal: click to type"
            />
          </section>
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
