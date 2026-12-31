import { defineConfig } from "vite";
import preact from "@preact/preset-vite";
import tailwindcss from "@tailwindcss/vite";

import { tecosAssets } from "./tecos-assets.mjs";

// The code imports `react`; package.json points `react` and `react-dom` at
// Preact's compatibility layer. Switching to React is replacing those two
// entries with React itself and this preset with React's own plugin.
//
// @tecos supplies the card format. @core holds the machine and shared browser logic.
export default defineConfig({
  base: "./",
  plugins: [preact(), tailwindcss(), tecosAssets()],
  resolve: {
    alias: {
      "@tecos": new URL("../tec-os", import.meta.url).pathname,
      "@core": new URL("../src", import.meta.url).pathname,
      "@": new URL("./src", import.meta.url).pathname,
      fs: new URL("../stub/fs.mjs", import.meta.url).pathname,
    },
  },
  server: { fs: { allow: [".", "../tec-os", "../src", "../stub"] } },
});
