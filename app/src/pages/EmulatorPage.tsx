import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { Link } from "wouter";
import { ChevronDown } from "lucide-react";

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
import "@/emulator/emulator.css";

const select = "border-input bg-background h-8 rounded-md border px-2 text-sm";

/**
 * The two displays, made once and moved between the main spot and the side
 * spot as Tecos's console moves: a canvas keeps its context and drawing when
 * it moves, so neither is rebuilt.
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

// The TEC-1G running Tecos: its screens, front panel and serial console, and
// the controls the Viewer has. The machine lives in emulator.mjs and keeps
// running when this page isn't shown; the page attaches its elements to it.
export function EmulatorPage() {
  useTitle("Emulator");
  const machine = useRef<HTMLDivElement>(null);
  const [displays] = useState(makeDisplays);
  const mainSpot = useRef<HTMLDivElement>(null);
  const sideSpot = useRef<HTMLDivElement>(null);
  const panelSpot = useRef<HTMLDivElement>(null);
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

  // The display Tecos's console is on takes the main spot; the other goes under the front panel.
  useLayoutEffect(() => {
    const { lcd, glcdFrame, vdp } = displays;
    const [main, panel, side] =
      now.console === "lcd" ? [[lcd], [], [glcdFrame, vdp]] : now.console === "glcd" ? [[glcdFrame], [lcd], [vdp]] : [[vdp], [lcd], [glcdFrame]];
    mainSpot.current!.replaceChildren(...main);
    panelSpot.current!.replaceChildren(...panel);
    sideSpot.current!.replaceChildren(...side);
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
            <DropdownMenuLabel>Change card: power off, put it in, power on</DropdownMenuLabel>
            {cards.map((card) => (
              <DropdownMenuItem key={card.id} disabled={card.id === now.card?.id} onSelect={() => emulator.insert(card.id)}>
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
          <Link href={routes.card(now.card.id)} className="text-muted-foreground text-sm hover:underline">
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
            title="The display Tecos's console is on, and starts on next time: the page writes it in STARTUP.CMD. Changing it restarts the machine on that display. CON LCD, CON GLCD and CON VDP move the console at the prompt, and this follows"
            onChange={(e) => {
              emulator.setDisplay(e.currentTarget.value as "lcd" | "glcd" | "vdp");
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
          title="The reset button: RAM and the card keep their contents, and each drive keeps the volume CD put on it; writes Tecos hasn't put on the card yet are lost, as on the board"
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
          title="Power cycle: RAM is lost and the card is kept; the card's own drives and startup come back. Writes Tecos hasn't put on the card yet are lost, as on the board"
          onClick={() => {
            emulator.powerCycle();
            giveKeys();
          }}
        >
          Power cycle
        </Button>
        <Button variant="outline" size="sm" disabled={!power} data-testid="pause"
          onClick={() => {
            emulator.setRunning(!now.running);
            giveKeys();
          }}
        >
          {now.running ? "Pause" : "Run"}
        </Button>
        <span className="text-muted-foreground text-sm tabular-nums" data-testid="speed" data-window={now.speedWindow}>
          {!power ? "" : now.running ? (now.mhz ? `${now.mhz} MHz` : "") : "paused"}
        </span>
        <span
          className={`ml-auto rounded-full border px-2 py-0.5 text-xs ${keys ? "border-emerald-600 text-emerald-700 dark:text-emerald-400" : "text-muted-foreground"}`}
          data-testid="keys"
          title="Click a screen or the front panel to type on the TEC-1G"
        >
          Keys: {keys ? "TEC-1G" : "page"}
        </span>
      </div>

      {now.card && (
        <p className="text-muted-foreground px-4 pt-2 font-mono text-xs" data-testid="drives">
          {now.drives.map((d) => `${d.drive}: ${d.label}`).join("   ")}
        </p>
      )}
      {now.problem && (
        <p role="alert" className="text-destructive px-4 pt-3 text-sm">
          {now.problem}
        </p>
      )}
      {!now.card && now.power === "off" && (
        <div className="flex items-center gap-2 px-4 pt-3 text-sm">
          <span className="text-muted-foreground">No card in the emulator.</span>
          <Button size="sm" onClick={() => emulator.insert()}>
            Put in the card used last
          </Button>
        </div>
      )}

      <div ref={machine} tabIndex={-1} className="grid gap-4 p-4 outline-none lg:grid-cols-[3fr_2fr]" data-console={now.console}>
        <section className="flex flex-col gap-2">
          {/* The main spot: the display Tecos's console is on. */}
          <div ref={mainSpot} data-testid="main-spot" />
          <div ref={el.touchkeys} data-testid="touchkeys" className="touchkeys" role="toolbar" aria-label="Keys a phone keyboard lacks">
            <button type="button" tabIndex={-1} data-key="Control" aria-pressed="false">
              Ctrl
            </button>
            <button type="button" tabIndex={-1} data-key="Escape">
              Esc
            </button>
            <button type="button" tabIndex={-1} data-key="Tab">
              Tab
            </button>
            <button type="button" tabIndex={-1} data-key="ArrowLeft" aria-label="Left">
              ←
            </button>
            <button type="button" tabIndex={-1} data-key="ArrowUp" aria-label="Up">
              ↑
            </button>
            <button type="button" tabIndex={-1} data-key="ArrowDown" aria-label="Down">
              ↓
            </button>
            <button type="button" tabIndex={-1} data-key="ArrowRight" aria-label="Right">
              →
            </button>
          </div>
          <p className="text-muted-foreground text-sm">
            Click a screen or the front panel, then type: the keys go to the TEC-1G's matrix keyboard. On a phone, tap a
            display to bring up the keyboard. <code>CON LCD</code>, <code>CON GLCD</code> and <code>CON VDP</code> move the
            console between the displays, and the one it is on takes the main spot. The serial terminal is the console after{" "}
            <code>CON TTY</code>; <code>CON CRT</code> or <code>CON UC1</code> comes back.
          </p>
        </section>

        <div className="flex flex-col gap-4">
          <section className="board flex flex-col gap-3 rounded-lg p-3" aria-label="TEC-1G front panel">
            <div ref={el.digits} className="digits" />
            {/* The LCD's place on the panel, empty while it holds the console in the main spot. */}
            <div ref={panelSpot} data-testid="panel-spot" />
            <div ref={el.leds} className="leds self-start" aria-label="8 by 8 RGB LEDs" />
            <div ref={el.latch} className="latch" />
          </section>
          {/* The side spot: the displays the console isn't on. */}
          <div ref={sideSpot} data-testid="side-spot" className="flex flex-col gap-4" />

          <section aria-label="Serial console">
            <h2 className="mb-1 text-sm font-medium">
              Serial console <span className="text-muted-foreground font-normal">4800 baud</span>
            </h2>
            <pre ref={el.serial} data-testid="serial" className="serial" tabIndex={0} aria-label="Serial terminal: click to type" />
          </section>

          <section aria-label="Card saving" className="text-muted-foreground border-l-2 border-emerald-500 pl-3 text-sm">
            <p data-testid="guest">{now.guest}</p>
            <p data-testid="saving" role="status" aria-live="polite">
              {now.saving}
            </p>
            <p className="mt-1 text-xs">
              What Tecos has written to the card is saved in this browser every few seconds, and Export image takes it
              as it is now. Pending guest data and a program's unclosed files aren't on the card until Tecos writes
              them; Reset and Power cycle don't write them first. Browser storage can fail or be cleared.
            </p>
            <details className="mt-2 text-xs" data-testid="recover-shell">
              <summary className="cursor-pointer">Recover the shell after changing A:'s directory</summary>
              <p className="mt-1">
                At the bare prompt, list the volumes and put SYSTEM back on A:, choose user area 0, then load the shell.
                CD changes the volume a drive has.
              </p>
              <pre className="bg-muted my-1 rounded p-2 font-mono">{"A>CD ?\nA>CD A:SYSTEM\nA>USER 0\nA>SHELL.SVC"}</pre>
              <p>A reset keeps the volume CD put on A:; Power cycle gives the card's own drives back.</p>
            </details>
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
