import { defineConfig } from "vite";
import preact from "@preact/preset-vite";
import tailwindcss from "@tailwindcss/vite";

// The code imports `react`; package.json points `react` and `react-dom` at
// Preact's compatibility layer. Switching to React is replacing those two
// entries with React itself and this preset with React's own plugin.
export default defineConfig({
  base: "./",
  plugins: [preact(), tailwindcss()],
  resolve: {
    alias: { "@": new URL("./src", import.meta.url).pathname },
  },
});
