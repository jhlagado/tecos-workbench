// Every page's address. Hash routes, so the application works from GitHub
// Pages, from its own subdomain and from a file alike.
export const routes = {
  cards: "/",
  card: (id: string) => `/cards/${encodeURIComponent(id)}`,
  emulator: "/emulator",
} as const;

// The Viewer keeps its own address while the Workbench is built.
export const viewerAddress = "https://jhlagado.github.io/tecos-viewer/";
