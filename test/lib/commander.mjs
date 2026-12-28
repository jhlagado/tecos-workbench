import { readFileSync } from "node:fs";
import { findVolume, parseContainer, volumePayload } from "../../tec-os/tools/lib/container.mjs";
import { CpmVolume } from "../../tec-os/tools/lib/cpmfs.mjs";
import { card } from "./assets.mjs";

export function disk(image, name) {
  const v = findVolume(parseContainer(image), name);
  return new CpmVolume(volumePayload(image, v), v.g);
}

// Default to the packaged starter. Before a starter refresh, exercise a
// candidate by replacing only SYSTEM's executable on the temporary card.
export async function commanderCard() {
  const image = await card();
  const candidate = process.env.CMDR_TEST_BINARY;
  if (candidate) disk(image, "SYSTEM").write("CMDR.COM", readFileSync(candidate));
  return image;
}
