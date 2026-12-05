import { useEffect, useState } from "react";

export type StorageState = "unknown" | "persistent" | "may be cleared";

// Whether the browser has promised to keep this site's storage. The status
// bar shows it, because the browser gives no warning before clearing it.
export function useStorageState(): StorageState {
  const [state, setState] = useState<StorageState>("unknown");
  useEffect(() => {
    navigator.storage?.persisted?.().then(
      (kept) => setState(kept ? "persistent" : "may be cleared"),
      () => setState("unknown"),
    );
  }, []);
  return state;
}
