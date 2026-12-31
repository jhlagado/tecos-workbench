/**
 * @file TEC-1G memory hook helpers for shadow/protect/expand behavior.
 */
import { decodeMemoryExpansionBank } from './sysctrl.mjs';
import {
  ADDR_MASK,
  BYTE_MASK,
  TEC1G_EXPAND_BANK_COUNT,
  TEC1G_EXPAND_END,
  TEC1G_EXPAND_SIZE,
  TEC1G_EXPAND_START,
  TEC1G_PROTECT_END,
  TEC1G_PROTECT_START,
  TEC1G_SHADOW_SIZE,
  TEC1G_SHADOW_START,
} from './panel.mjs';
function selectedExpansionBankIndex(state) {
  const physicalBank = state.memoryExpansionPhysicalBank;
  if (typeof physicalBank === 'number' && Number.isInteger(physicalBank)) {
    return physicalBank >= 0 && physicalBank < TEC1G_EXPAND_BANK_COUNT ? physicalBank : undefined;
  }
  const bankValue = state.memoryExpansionBankValue;
  if (typeof bankValue === 'number' && Number.isInteger(bankValue)) {
    const decoded = decodeMemoryExpansionBank(bankValue);
    return decoded.physicalBank >= 0 && decoded.physicalBank < TEC1G_EXPAND_BANK_COUNT
      ? decoded.physicalBank
      : undefined;
  }
  return state.bankA14 ? 1 : 0;
}
/**
 * Builds memory read/write hooks that apply TEC-1G shadow, protect, and banked expansion logic.
 */
export function createTec1gMemoryHooks(baseMemory, state) {
  const expandBanks = Array.from(
    { length: TEC1G_EXPAND_BANK_COUNT },
    () => new Uint8Array(TEC1G_EXPAND_SIZE),
  );
  const getExpandBank = () => {
    const index = selectedExpansionBankIndex(state);
    return index === undefined ? undefined : expandBanks[index];
  };
  const memRead = (addr) => {
    const masked = addr & ADDR_MASK;
    if (state.shadowEnabled && masked < TEC1G_SHADOW_SIZE) {
      const shadowAddr = TEC1G_SHADOW_START + masked;
      return baseMemory[shadowAddr] ?? 0;
    }
    if (masked >= TEC1G_EXPAND_START && masked <= TEC1G_EXPAND_END) {
      if (state.expandEnabled) {
        return getExpandBank()?.[masked - TEC1G_EXPAND_START] ?? 0;
      }
    }
    return baseMemory[masked] ?? 0;
  };
  const isMemoryWritable = (addr) => {
    const masked = addr & ADDR_MASK;
    if (masked >= TEC1G_SHADOW_START) {
      return false;
    }
    if (state.protectEnabled && masked >= TEC1G_PROTECT_START && masked <= TEC1G_PROTECT_END) {
      return false;
    }
    return true;
  };
  const writeVisibleMemory = (masked, value) => {
    if (masked >= TEC1G_EXPAND_START && masked <= TEC1G_EXPAND_END) {
      if (state.expandEnabled) {
        const bank = getExpandBank();
        if (bank !== undefined) {
          bank[masked - TEC1G_EXPAND_START] = value & BYTE_MASK;
        }
        return;
      }
    }
    baseMemory[masked] = value & BYTE_MASK;
  };
  const memWrite = (addr, value) => {
    const masked = addr & ADDR_MASK;
    if (!isMemoryWritable(masked)) {
      return;
    }
    writeVisibleMemory(masked, value);
  };
  const forceMemWrite = (addr, value) => {
    writeVisibleMemory(addr & ADDR_MASK, value);
  };
  return { expandBanks, memRead, memWrite, forceMemWrite, isMemoryWritable };
}
