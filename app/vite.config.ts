import { defineConfig } from "vite";
import preact from "@preact/preset-vite";
import tailwindcss from "@tailwindcss/vite";

import { tecosAssets } from "./tecos-assets.mjs";

// The code imports `react`; package.json points `react` and `react-dom` at
// Preact's compatibility layer. Switching to React is replacing those two
// entries with React itself and this preset with React's own plugin.
//
// @tecos is the tec-os submodule: the card library and the machine are
// Tecos's own. @viewer is the Viewer's modules at the top of the repository
// (keys, screens, guest cache and saving), shared until the Viewer's page
// goes. The machine's runtime reads files through fs only on a desktop; in
// the browser fs is a stub.
export default defineConfig({
  base: "./",
  plugins: [preact(), tailwindcss(), tecosAssets()],
  resolve: {
    alias: {
      "@tecos": new URL("../tec-os", import.meta.url).pathname,
      "@viewer": new URL("../src", import.meta.url).pathname,
      "@": new URL("./src", import.meta.url).pathname,
      fs: new URL("../stub/fs.mjs", import.meta.url).pathname,
    },
  },
  server: { fs: { allow: [".", "../tec-os", "../src", "../stub"] } },
});
