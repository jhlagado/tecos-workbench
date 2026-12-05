// The emulator module's interface; see emulator.mjs.

export type Snapshot = {
  card: { id: string; name: string } | null;
  power: "off" | "starting" | "on";
  running: boolean;
  mhz: string | null;
  width: "32" | "40" | "80";
  display: "tms" | "glcd";
  guest: string;
  saving: string;
  problem: string | null;
};

export type Elements = {
  machine: HTMLElement;
  tms: HTMLCanvasElement;
  lcd: HTMLCanvasElement;
  glcd: HTMLCanvasElement;
  digits: HTMLElement;
  leds: HTMLElement;
  latch: HTMLElement;
  serial: HTMLElement;
  phonekeys: HTMLTextAreaElement;
  touchkeys: HTMLElement;
};

export function subscribe(listener: () => void): () => void;
export function snapshot(): Snapshot;
export function attach(elements: Elements): void;
export function detach(): void;
export function start(): void;
export function insert(id?: string | null): Promise<void>;
export function powerOff(): Promise<void>;
export function powerCycle(): Promise<void>;
export function reset(): Promise<void>;
export function setWidth(width: Snapshot["width"]): Promise<void>;
export function setDisplay(display: Snapshot["display"]): Promise<void>;
export function setRunning(running: boolean): void;
export function machineHasKeys(target?: Element | null): boolean;
