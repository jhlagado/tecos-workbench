// The supplied ROM and its symbol map belong to the same build. A local
// Tecos image can use the board controls, but only a matching image may
// provide guest cache observations.
import { findVolume, parseContainer, volumePayload } from "@tecos/tools/lib/container.mjs";
import { CpmVolume } from "@tecos/tools/lib/cpmfs.mjs";
import { symbolsFromD8 } from "@core/machine/machine.mjs";
import { bindGuestProfile } from "@core/guest-cache.mjs";

async function fetchBytes(url) {
  const response = await fetch(url, { cache: "no-cache" });
  if (!response.ok) throw new Error(`${url}: HTTP ${response.status}`);
  return new Uint8Array(await response.arrayBuffer());
}

let rom = null;
export async function loadRom() {
  rom ??= (async () => {
    const [bytes, labels] = await Promise.all([
      fetchBytes("roms/tecos.rom"),
      fetch("roms/tecos.symbols.json", { cache: "no-cache" }).then((r) => r.json()),
    ]);
    const map = symbolsFromD8({ symbols: labels });
    return { rom: bytes, symbols: map, cacheBinding: await bindGuestProfile(bytes, map) };
  })();
  try {
    return await rom;
  } catch (error) {
    rom = null;
    throw error;
  }
}

export async function localRom(file, image) {
  let bytes;
  if (file) {
    if (file.size !== 16384) throw new Error("Choose a 16,384-byte Tecos ROM.");
    bytes = new Uint8Array(await file.arrayBuffer());
  } else {
    const volume = findVolume(parseContainer(image), "TECOS-SRC");
    bytes = new CpmVolume(volumePayload(image, volume), volume.g).read("TECOS.ROM");
  }
  if (bytes.length !== 16384) throw new Error("Choose a 16,384-byte Tecos ROM.");
  const { symbols, rom: supplied } = await loadRom();
  // The reset jump at C000h precedes the public TNA signature and ABI major.
  if (bytes[0] !== 0xc3 || bytes[2] < 0xc0 || String.fromCharCode(...bytes.subarray(3, 6)) !== "TNA" || bytes[6] !== supplied[6])
    throw new Error("This file has no compatible Tecos reset jump and ROM signature.");
  return { name: file?.name ?? "TECOS.ROM", rom: bytes, symbols, cacheBinding: await bindGuestProfile(bytes, symbols) };
}
