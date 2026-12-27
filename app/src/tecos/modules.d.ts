// Types for the parts of Tecos's own library the Workbench uses. The modules
// are JavaScript in the tec-os submodule; Vite resolves @tecos to it.

declare module "@tecos/tools/lib/format.mjs" {
  export type Geometry = {
    id: number;
    name: string;
    description: string;
    payloadBlocks: number;
    payloadBytes: number;
    dataBytes: number;
    blockBytes: number;
  };
  export const format: { blockBytes: number; header: { tableBlocks: number } };
  export function geometryByName(name: string): Geometry | undefined;
}

declare module "@tecos/tools/lib/container.mjs" {
  import type { Geometry } from "@tecos/tools/lib/format.mjs";
  export type VolumeInfo = {
    index: number;
    id: number;
    start: number;
    length: number;
    label: string;
    g: Geometry;
    readOnly: boolean;
    drive: string | null;
  };
  export type ContainerInfo = { containerBlocks: number; volumes: VolumeInfo[]; minor: number; drives: number };
  export type NewVolume = { geometry: string; label: string; mount?: string; readOnly?: boolean };
  export class ContainerError extends Error {}
  export function parseContainer(image: Uint8Array, options?: { requireLength?: boolean }): ContainerInfo;
  export function volumePayload(image: Uint8Array, volume: VolumeInfo): Uint8Array;
  export function createContainer(volumes: NewVolume[], options?: { align?: number; drives?: number }): Uint8Array;
}

declare module "@tecos/tools/lib/cpmfs.mjs" {
  import type { Geometry } from "@tecos/tools/lib/format.mjs";
  export type CpmFile = { user: number; name: string; bytes: number; records: number; readOnly: boolean; system: boolean };
  export class CpmError extends Error {}
  export function cpmName(name: string): Uint8Array;
  export class CpmVolume {
    constructor(payload: Uint8Array, geometry: Geometry, options?: { readOnly?: boolean });
    list(options?: { user?: number }): CpmFile[];
    read(name: string, options?: { user?: number }): Uint8Array;
    erase(name: string, user?: number, options?: { force?: boolean }): number;
    write(name: string, bytes: Uint8Array, options?: { user?: number; text?: boolean; system?: boolean }): unknown;
    freeBytes(): number;
    verify(): string[];
  }
}

declare module "@tecos/tools/lib/recipe.mjs" {
  export function buildRecipe(recipe: unknown, fetchFile: (url: string) => Promise<Uint8Array>): Promise<Uint8Array>;
}

// The rule for text files on and off the card, from the shared core (src/text.mjs).
declare module "@core/text.mjs" {
  export type TextMode = "auto" | "text" | "raw";
  export function chooseText(mode: TextMode, name: string, bytes: Uint8Array): boolean;
  export function fromCard(mode: TextMode, name: string, bytes: Uint8Array): Uint8Array;
}
