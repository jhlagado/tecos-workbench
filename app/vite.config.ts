import { defineConfig } from "vite";
import preact from "@preact/preset-vite";
import tailwindcss from "@tailwindcss/vite";

import { starterCard } from "./starter-card.mjs";

// The code imports `react`; package.json points `react` and `react-dom` at
// Preact's compatibility layer. Switching to React is replacing those two
// entries with React itself and this preset with React's own plugin.
//
// @tecos is the tec-os submodule: the card library is Tecos's own.
export default defineConfig({
  base: "./",
  plugins: [preact(), tailwindcss(), starterCard()],
  resolve: {
    alias: {
      "@tecos": new URL("../tec-os", import.meta.url).pathname,
      "@": new URL("./src", import.meta.url).pathname,
    },
  },
  server: { fs: { allow: [".", "../tec-os"] } },
});
