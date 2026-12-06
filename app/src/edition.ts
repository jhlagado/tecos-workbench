// The Workbench Preview is the same page built with VITE_WORKBENCH_PREVIEW=1
// by tools/preview.mjs, from whichever Tecos commit it was given. It keeps a
// card library and settings of its own, so its first visit makes a starter
// card from that Tecos, and it says it is the Preview.
export const PREVIEW = import.meta.env?.VITE_WORKBENCH_PREVIEW === "1";
export const LIBRARY = PREVIEW ? "tecos-workbench-preview" : "tecos-workbench";
export const NAME = PREVIEW ? "Tecos Workbench Preview" : "Tecos Workbench";
