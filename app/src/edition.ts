// The Workbench Preview is the same page built with VITE_WORKBENCH_PREVIEW=1
// by tools/preview.mjs, from whichever Tecos commit it was given. It keeps a
// card library and settings of its own, so its first visit makes a starter
// card from that Tecos, and it says it is the Preview.
// Keep LIVE cards and display settings separate from both editions.
export const LIVE = import.meta.env?.VITE_WORKBENCH_LIVE === "1";
export const PREVIEW = import.meta.env?.VITE_WORKBENCH_PREVIEW === "1";
export const LIBRARY = LIVE ? "tecos-workbench-live-test" : PREVIEW ? "tecos-workbench-preview" : "tecos-workbench";
export const NAME = LIVE ? "Tecos Workbench · LIVE test" : PREVIEW ? "Tecos Workbench Preview" : "Tecos Workbench";
