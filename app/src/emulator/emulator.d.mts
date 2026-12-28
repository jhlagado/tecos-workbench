// The emulator module's interface; see emulator.mjs.

export type Snapshot = {
  customRom: string | null;
  card: { id: string; name: string } | null;
  /** The drives and their volumes, as the machine has them once Tecos has started, else as the card mounts them. */
  drives: { drive: string; index: number; label: string }[];
  liveDrives: boolean;
  /** Whether the card can be changed now: Tecos is waiting at its prompt (WB-6). */
  editable: boolean;
  reader: boolean;
  power: "off" | "starting" | "on";
  running: boolean;
  mhz: string | null;
  /** How many one-second windows the speed has been measured over. */
  speedWindow: number;
  width: "32" | "40" | "80";
  /** The display Tecos starts on, which STARTUP.CMD names. */
  display: "lcd" | "glcd" | "vdp";
  /** The display Tecos's console is on now, its pane open and on top. */
  console: "lcd" | "glcd" | "vdp";
  guest: string;
  saving: string;
  saveFailure: string | null;
  /** Why Change card or Power off left the card in, while the page asks whether to discard its unsaved changes. */
  refused: string | null;
  problem: string | null;
};

export type Elements = {
  machine: HTMLElement;
  vdp: HTMLCanvasElement;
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
export function discardUnsaved(): Promise<void>;
export function keepCard(): void;
export function editCard(change: (image: Uint8Array) => Uint8Array): Promise<void>;
export function bootRom(id: string, file?: File): Promise<void>;
export function restoreRom(): Promise<void>;
export function powerCycle(): Promise<void>;
export function reset(): Promise<void>;
export function setWidth(width: Snapshot["width"]): Promise<void>;
export function setDisplay(display: Snapshot["display"]): Promise<void>;
export function setRunning(running: boolean): void;
export function machineHasKeys(target?: Element | null): boolean;
export function commanderKey(key: string, ctrlKey?: boolean, touch?: boolean, shiftKey?: boolean): void;
