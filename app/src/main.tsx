import "./preact-timing";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import "./index.css";
import { LIBRARY } from "./edition";

// Light or dark follows the system's setting.
const dark = matchMedia("(prefers-color-scheme: dark)");
const applyTheme = () => document.documentElement.classList.toggle("dark", dark.matches);
applyTheme();
dark.addEventListener("change", applyTheme);

// A visit with no page in its address opens the page the last visit was on,
// the Cards page or the Emulator; a first visit opens the Emulator, which
// starts the starter card as soon as it is made.
const PAGE_KEY = `${LIBRARY}.page`;
const pages = ["/", "/emulator"];
const pageOf = () => location.hash.replace(/^#/, "") || "/";
try {
  const last = localStorage.getItem(PAGE_KEY) ?? "/emulator";
  if (pageOf() === "/" && pages.includes(last) && last !== "/") location.replace(`#${last}`);
  addEventListener("hashchange", () => {
    if (pages.includes(pageOf())) localStorage.setItem(PAGE_KEY, pageOf());
  });
} catch {
  // No storage: every visit opens the Cards page.
}

createRoot(document.getElementById("app")!).render(<App />);
