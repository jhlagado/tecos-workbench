import { millisecondsToClocks } from './display-types.mjs';

/** Fast clock frequency (4MHz) */
export const TEC_FAST_HZ = 4000000;
/** Cycles before speaker is silenced due to inactivity */
export const TEC_SILENCE_CYCLES = 10000;
// ============================================================================
// Memory Map Constants
// ============================================================================
/** Byte mask for 8-bit values */
export const BYTE_MASK = 0xff;
/** Address mask for 16-bit addresses */
export const ADDR_MASK = 0xffff;
/** TEC-1G shadow ROM start address */
export const TEC1G_SHADOW_START = 0xc000;
/** TEC-1G shadow ROM end address */
export const TEC1G_SHADOW_END = 0xc7ff;
/** TEC-1G shadow ROM size */
export const TEC1G_SHADOW_SIZE = 0x0800;
/** TEC-1G expansion memory start */
export const TEC1G_EXPAND_START = 0x8000;
/** TEC-1G expansion memory end */
export const TEC1G_EXPAND_END = 0xbfff;
/** TEC-1G expansion memory size (16KB) */
export const TEC1G_EXPAND_SIZE = 0x4000;
/** TEC-1G supported expansion slots: two legacy banks plus seven additional banks. */
export const TEC1G_EXPAND_BANK_COUNT = 9;
/** TEC-1G RAM protection start */
export const TEC1G_PROTECT_START = 0x4000;
/** TEC-1G RAM protection end */
export const TEC1G_PROTECT_END = 0x7fff;
// ============================================================================
// Display Utilities
// ============================================================================
/**
 * Updates the 7-segment display digits based on latch values.
 * @param digits - Array of digit values to update
 * @param digitLatch - Current digit select latch (bits 0-5)
 * @param segmentLatch - Current segment latch value
 * @returns True if any digit was updated
 */
export function updateDisplayDigits(digits, digitLatch, segmentLatch) {
  const mask = digitLatch & 0x3f;
  if (mask === 0) {
    return false;
  }
  for (let i = 0; i < digits.length; i += 1) {
    if (mask & (1 << i)) {
      digits[i] = segmentLatch & 0xff;
    }
  }
  return true;
}
const SEVEN_SEGMENT_SCAN_QUEUE_LIMIT = 240;
export function createSevenSegmentDutyState(digitCount, cycle = 0) {
  return {
    activeDigitLatch: 0,
    activeSegmentLatch: 0,
    digitsVisitedMask: 0,
    lastActivityCycle: -1,
    lastCycle: cycle,
    windowStartCycle: cycle,
    segmentOnCycles: Array.from({ length: digitCount * 8 }, () => 0),
    segmentIntensities: Array.from({ length: digitCount * 8 }, () => 0),
    scanCycles: [],
    scanDroppedCycles: 0,
    scanNextCycleId: 0,
    scanActiveStartCycle: null,
    scanFrameStartCycle: null,
    scanPhases: [],
    scanSeenDigitMask: 0,
    scanStopped: false,
  };
}
export function recordSevenSegmentDutyTransition(state, cycle, nextDigitLatch, nextSegmentLatch) {
  accumulateSevenSegmentDuty(state, cycle);
  recordActiveSevenSegmentScanPhase(state, cycle);
  const nextActiveDigitLatch = nextDigitLatch & BYTE_MASK;
  const nextActiveSegmentLatch = nextSegmentLatch & BYTE_MASK;
  const electricalStateChanged =
    state.activeDigitLatch !== nextActiveDigitLatch || state.activeSegmentLatch !== nextActiveSegmentLatch;
  const nextDigitMask = nextActiveDigitLatch & digitMaskForSevenSegmentState(state);
  let frameComplete = false;
  if (nextDigitMask !== 0) {
    frameComplete =
      (state.digitsVisitedMask & nextDigitMask) !== 0 &&
      state.digitsVisitedMask === digitMaskForSevenSegmentState(state);
    if (frameComplete) {
      state.digitsVisitedMask = 0;
    }
    state.digitsVisitedMask |= nextDigitMask;
  }
  if (electricalStateChanged) {
    state.lastActivityCycle = cycle;
    state.scanStopped = false;
  }
  state.activeDigitLatch = nextActiveDigitLatch;
  state.activeSegmentLatch = nextActiveSegmentLatch;
  state.scanActiveStartCycle = nextDigitMask === 0 ? null : cycle;
  return frameComplete;
}
/**
 * Clears committed output when both visual latches are explicitly zero.
 * This is separate from transition recording so callers can still use a
 * blank transition to terminate and inspect an accumulated duty interval.
 */
export function clearSevenSegmentIntensitiesIfBlank(state, cycle) {
  const digitMask = state.activeDigitLatch & digitMaskForSevenSegmentState(state);
  const segmentMask = state.activeSegmentLatch & BYTE_MASK;
  if (digitMask !== 0 || segmentMask !== 0) {
    return false;
  }
  const displayWasActive =
    state.segmentOnCycles.some((value) => value !== 0) ||
    state.segmentIntensities.some((value) => value !== 0);
  state.digitsVisitedMask = 0;
  state.lastCycle = cycle;
  state.windowStartCycle = cycle;
  state.segmentOnCycles.fill(0);
  state.segmentIntensities.fill(0);
  state.scanActiveStartCycle = null;
  state.scanFrameStartCycle = null;
  state.scanPhases.length = 0;
  state.scanSeenDigitMask = 0;
  return displayWasActive;
}
export function collectSevenSegmentIntensities(state, cycle) {
  accumulateSevenSegmentDuty(state, cycle);
  const elapsedCycles = Math.max(1, cycle - state.windowStartCycle);
  const intensities = state.segmentOnCycles.map((onCycles) =>
    Math.max(0, Math.min(1, onCycles / elapsedCycles)),
  );
  state.segmentIntensities = intensities;
  state.segmentOnCycles.fill(0);
  state.windowStartCycle = cycle;
  state.lastCycle = cycle;
  state.digitsVisitedMask = 0;
  state.lastActivityCycle = -1;
  return intensities;
}
export function readSevenSegmentIntensities(state) {
  return [...state.segmentIntensities];
}
export function maybeCommitSevenSegmentIntensitiesOnIdle(state, cycle, clockHz, idleMs = 40) {
  if (state.lastActivityCycle < 0) {
    return false;
  }
  const idleCycles = millisecondsToClocks(clockHz, idleMs);
  if (idleCycles <= 0 || cycle - state.lastActivityCycle < idleCycles) {
    return false;
  }
  if ((state.activeDigitLatch & digitMaskForSevenSegmentState(state)) === 0) {
    state.digitsVisitedMask = 0;
    state.lastActivityCycle = -1;
    state.lastCycle = cycle;
    state.windowStartCycle = cycle;
    state.segmentOnCycles.fill(0);
    state.segmentIntensities.fill(0);
    state.scanActiveStartCycle = null;
    state.scanFrameStartCycle = null;
    state.scanPhases.length = 0;
    state.scanSeenDigitMask = 0;
    state.scanStopped = true;
    return true;
  }
  collectSevenSegmentIntensities(state, cycle);
  return true;
}
function digitMaskForSevenSegmentState(state) {
  const digitCount = Math.max(0, Math.floor(state.segmentOnCycles.length / 8));
  return digitCount >= 31 ? 0x7fffffff : (1 << digitCount) - 1;
}
function recordActiveSevenSegmentScanPhase(state, cycle) {
  const digitMask = state.activeDigitLatch & digitMaskForSevenSegmentState(state);
  if (digitMask === 0 || state.scanActiveStartCycle === null) {
    return;
  }
  const fullDigitMask = digitMaskForSevenSegmentState(state);
  if ((state.scanSeenDigitMask & digitMask) !== 0) {
    state.scanPhases.length = 0;
    state.scanSeenDigitMask = 0;
    state.scanFrameStartCycle = state.scanActiveStartCycle;
  } else if (state.scanSeenDigitMask === 0) {
    state.scanFrameStartCycle = state.scanActiveStartCycle;
  }
  state.scanPhases.push({
    digitMask,
    segments: state.activeSegmentLatch & BYTE_MASK,
    dwellCycles: Math.max(0, cycle - state.scanActiveStartCycle),
  });
  state.scanSeenDigitMask |= digitMask;
  if (state.scanSeenDigitMask !== fullDigitMask) {
    return;
  }
  state.scanCycles.push({
    id: state.scanNextCycleId,
    startCycle: state.scanFrameStartCycle ?? cycle,
    endCycle: cycle,
    phases: state.scanPhases.map((phase) => ({ ...phase })),
  });
  state.scanNextCycleId += 1;
  state.scanPhases.length = 0;
  state.scanSeenDigitMask = 0;
  state.scanFrameStartCycle = null;
  if (state.scanCycles.length > SEVEN_SEGMENT_SCAN_QUEUE_LIMIT) {
    const dropCount = state.scanCycles.length - SEVEN_SEGMENT_SCAN_QUEUE_LIMIT;
    state.scanCycles.splice(0, dropCount);
    state.scanDroppedCycles += dropCount;
  }
}
function accumulateSevenSegmentDuty(state, cycle) {
  const duration = Math.max(0, cycle - state.lastCycle);
  if (duration === 0) {
    return;
  }
  const digitMask = state.activeDigitLatch & digitMaskForSevenSegmentState(state);
  const segmentMask = state.activeSegmentLatch & BYTE_MASK;
  if (digitMask !== 0 && segmentMask !== 0) {
    for (let digit = 0; digit < state.segmentOnCycles.length / 8; digit += 1) {
      if ((digitMask & (1 << digit)) === 0) {
        continue;
      }
      for (let segment = 0; segment < 8; segment += 1) {
        if ((segmentMask & (1 << segment)) !== 0) {
          state.segmentOnCycles[digit * 8 + segment] += duration;
        }
      }
    }
  }
  state.lastCycle = cycle;
}
/**
 * Updates an LED matrix row based on row mask and latch value.
 * @param matrix - Array of matrix column values to update
 * @param rowMask - Row select mask (one bit set)
 * @param matrixLatch - Current matrix latch value
 * @returns True if the matrix was updated
 */
export function updateMatrixRow(matrix, rowMask, matrixLatch) {
  const rowIndex = rowMask ? Math.log2(rowMask & 0xff) : -1;
  if (!Number.isFinite(rowIndex) || rowIndex < 0 || rowIndex > 7) {
    return false;
  }
  matrix[rowIndex] = matrixLatch & 0xff;
  return true;
}
// ============================================================================
// Speaker Utilities
// ============================================================================
/**
 * Calculates speaker frequency based on edge timing.
 * @param clockHz - Clock frequency in Hz
 * @param cycleDelta - Cycles since last edge
 * @returns Calculated frequency in Hz
 */
export function calculateSpeakerFrequency(clockHz, cycleDelta) {
  if (cycleDelta <= 0 || clockHz <= 0) {
    return 0;
  }
  return Math.round(clockHz / 2 / cycleDelta);
}
