import { useEffect, useState } from "react";

import { starterRecipe } from "@/tecos/card";

// Only the page that needs a release check subscribes. Superseded responses
// must never replace a newer result, even if the browser ignores cancellation.
function watch<T>(read: (signal: AbortSignal) => Promise<T>, show: (value: T) => void, failed?: () => void) {
  let request: AbortController;
  const check = async () => {
    request?.abort();
    request = new AbortController();
    const { signal } = request;
    try {
      const value = await read(AbortSignal.any([signal, AbortSignal.timeout(15000)]));
      if (!signal.aborted) show(value);
    } catch {
      if (!signal.aborted) failed?.();
    }
  };
  void check();
  window.addEventListener("focus", check);
  const timer = window.setInterval(check, 5 * 60_000);
  return () => {
    request.abort();
    window.removeEventListener("focus", check);
    window.clearInterval(timer);
  };
}

export function useStarterRevision() {
  const [revision, setRevision] = useState<string | null | undefined>();
  useEffect(() => watch(async (signal) => (await starterRecipe(signal)).revision, setRevision, () => setRevision(null)), []);
  return revision;
}

async function liveBuild(signal: AbortSignal) {
  const response = await fetch("build.json", { cache: "no-store", signal });
  if (!response.ok) throw new Error("Build unavailable");
  const build = await response.json();
  const commits = [build.workbench?.commit, build.tecos?.commit];
  if (build.format !== "tecos-workbench-build-v1" || !commits.every((id) => typeof id === "string" && /^[a-f0-9]{40}$/.test(id))) {
    throw new Error("Invalid build");
  }
  return commits.join("/");
}

export function useUpdate() {
  const [updated, setUpdated] = useState(false);
  useEffect(() => {
    const loaded = document.querySelector<HTMLMetaElement>('meta[name="workbench-build"]')?.content;
    if (loaded) return watch(liveBuild, (live) => setUpdated(live !== loaded));
  }, []);
  return updated;
}
