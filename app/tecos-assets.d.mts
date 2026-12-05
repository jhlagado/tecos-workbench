import type { Plugin } from "vite";

type Side = { commit: string; clean: boolean };
export type SourceState = { workbench: Side; tecos: Side };

export function tecosAssets(): Plugin;
export function sourceState(): SourceState;
export function outputHashes(dir: string): Record<string, string>;
export function buildLabel(state: SourceState): string;
