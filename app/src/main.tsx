import "./preact-timing";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import "./index.css";

// Light or dark follows the system's setting.
const dark = matchMedia("(prefers-color-scheme: dark)");
const applyTheme = () => document.documentElement.classList.toggle("dark", dark.matches);
applyTheme();
dark.addEventListener("change", applyTheme);

createRoot(document.getElementById("app")!).render(<App />);
