/**
 * @file TEC-1G system control register decoder.
 * Port 0xFF controls memory mapping and protection features.
 */
/**
 * Decodes the four-bit TEC-1G memory expansion bank field.
 *
 * The low bit preserves legacy two-page expand behavior. The upper three bits
 * select the extension group: zero means legacy mode; values 1-7 select seven
 * additional 16K expansion windows.
 */
export function decodeMemoryExpansionBank(value) {
  const bankValue = value & 0x0f;
  const legacyBank = bankValue & 0x01;
  const upperSelector = bankValue >> 1;
  if (upperSelector === 0) {
    return {
      mode: 'legacy',
      legacyBank,
      extendedWindow: null,
      physicalBank: legacyBank,
    };
  }
  const extendedWindow = upperSelector - 1;
  return {
    mode: 'extended',
    legacyBank,
    extendedWindow,
    physicalBank: 2 + extendedWindow,
  };
}
/**
 * Decodes the TEC-1G system control register value.
 *
 * Bit layout (U13 74HCT273):
 * - Bit 0: ~SHADOW (active low — 0 = shadow on)
 * - Bit 1: PROTECT (1 = write-protect 0x4000-0x7FFF)
 * - Bit 2: EXPAND (1 = expansion window at 0x8000-0xBFFF)
 * - Bit 3: E_A14 / Memory Expansion bit 0
 * - Bit 4: Memory Expansion bit 1
 * - Bit 5: Memory Expansion bit 2
 * - Bit 6: Memory Expansion bit 3
 * - Bit 7: CAPS (caps lock)
 *
 * @param value - Raw port 0xFF value
 * @returns Decoded system control state
 */
export const decodeSysCtrl = (value) => {
  const masked = value & 0xff;
  const memoryExpansionBankValue = (masked >> 3) & 0x0f;
  const memoryExpansion = decodeMemoryExpansionBank(memoryExpansionBankValue);
  return {
    shadowEnabled: (masked & 0x01) === 0,
    protectEnabled: (masked & 0x02) !== 0,
    expandEnabled: (masked & 0x04) !== 0,
    bankA14: (masked & 0x08) !== 0,
    memoryExpansionBankBits: [
      (masked & 0x08) !== 0,
      (masked & 0x10) !== 0,
      (masked & 0x20) !== 0,
      (masked & 0x40) !== 0,
    ],
    memoryExpansionBankValue,
    memoryExpansionMode: memoryExpansion.mode,
    memoryExpansionLegacyBank: memoryExpansion.legacyBank,
    memoryExpansionExtendedWindow: memoryExpansion.extendedWindow,
    memoryExpansionPhysicalBank: memoryExpansion.physicalBank,
    capsLock: (masked & 0x80) !== 0,
  };
};
