import { useSyncExternalStore } from "react";

import { snapshot, subscribe } from "./emulator.mjs";

/** The emulator's state as components show it: the card, power, speed, saving. */
export const useEmulator = () => useSyncExternalStore(subscribe, snapshot);
