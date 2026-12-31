/**
 * @file TEC-1G runtime state definitions and initialization helpers.
 */
import { CycleClock } from './cycle-clock.mjs';
import { TEC_FAST_HZ, createSevenSegmentDutyState } from './panel.mjs';
import {
  TEC1G_LCD_ARROW_LEFT,
  TEC1G_LCD_ARROW_RIGHT,
  TEC1G_LCD_ROW0_START,
  TEC1G_LCD_SPACE,
  TEC1G_MASK_BYTE,
  TEC1G_MASK_LOW7,
} from './constants.mjs';
import { createGlcdState } from './glcd.mjs';
import { Tms9918 } from './tms9918.mjs';
/**
 * Creates the initial mutable TEC-1G runtime state object.
 */
export function createTec1gInitialState(params) {
  const { config, matrixMode, initialSysCtrl, initialSysCtrlDecoded, cartridgePresentDefault } = params;
  const state = {
    display: {
      digits: Array.from({ length: 6 }, () => 0),
      segmentDuty: createSevenSegmentDutyState(6),
      ledMatrixRedRows: Array.from({ length: 8 }, () => 0),
      ledMatrixGreenRows: Array.from({ length: 8 }, () => 0),
      ledMatrixBlueRows: Array.from({ length: 8 }, () => 0),
      matrixScanCycles: [],
      matrixDroppedScanCycles: 0,
      matrixNextScanCycleId: 0,
      matrixActiveStartCycle: null,
      matrixFrameStartCycle: null,
      matrixScanRows: Array.from({ length: 8 }, () => null),
      matrixScanRowOrder: [],
      matrixScanSeenMask: 0,
      digitLatch: 0,
      segmentLatch: 0,
      ledMatrixRowLatch: 0,
      ledMatrixRedLatch: 0,
      ledMatrixGreenLatch: 0,
      ledMatrixBlueLatch: 0,
      glcdCtrl: createGlcdState(),
      tms9918: new Tms9918(),
    },
    input: {
      matrixKeyStates: new Uint8Array(16).fill(TEC1G_MASK_BYTE),
      matrixPendingKeyStates: new Uint8Array(16).fill(TEC1G_MASK_BYTE),
      matrixPendingDirty: false,
      matrixLastReadRow: null,
      matrixModeEnabled: matrixMode,
      joystickState: 0,
      keyValue: TEC1G_MASK_LOW7,
      resetKeyValue: null,
      keyReleaseEventId: null,
      keyUserHeld: false,
      keyHeldCode: TEC1G_MASK_LOW7,
      keyMinPulseDone: true,

      shiftKeyActive: false,
      rawKeyActive: false,
    },
    audio: {
      speaker: false,
      speakerHz: 0,
      lastEdgeCycle: null,
      silenceEventId: null,
    },
    lcdCtrl: {
      lcd: Array.from({ length: 80 }, () => TEC1G_LCD_SPACE),
      lcdAddr: TEC1G_LCD_ROW0_START,
      lcdAddrMode: 'ddram',
      lcdEntryIncrement: true,
      lcdEntryShift: false,
      lcdDisplayOn: true,
      lcdCursorOn: false,
      lcdCursorBlink: false,
      lcdDisplayShift: 0,
      lcdCgram: new Uint8Array(64),
      lcdCgramAddr: 0,
      lcdFunction: {
        dataLength8: true,
        lines2: true,
        font5x8: true,
      },
    },
    timing: {
      cycleClock: new CycleClock(),
      lastUpdateMs: 0,
      pendingUpdate: false,
      clockHz: TEC_FAST_HZ,
      speedMode: 'fast',
      updateMs: config.updateMs,
      yieldMs: config.yieldMs,
    },
    system: {
      sysCtrl: initialSysCtrl,
      shadowEnabled: initialSysCtrlDecoded.shadowEnabled,
      protectEnabled: initialSysCtrlDecoded.protectEnabled,
      expandEnabled: initialSysCtrlDecoded.expandEnabled,
      bankA14: initialSysCtrlDecoded.bankA14,
      memoryExpansionBankValue: initialSysCtrlDecoded.memoryExpansionBankValue,
      memoryExpansionMode: initialSysCtrlDecoded.memoryExpansionMode,
      memoryExpansionLegacyBank: initialSysCtrlDecoded.memoryExpansionLegacyBank,
      memoryExpansionExtendedWindow: initialSysCtrlDecoded.memoryExpansionExtendedWindow,
      memoryExpansionPhysicalBank: initialSysCtrlDecoded.memoryExpansionPhysicalBank,
      capsLock: initialSysCtrlDecoded.capsLock,
      cartridgePresent: cartridgePresentDefault,
      gimpSignal: config.gimpSignal,
    },
  };
  state.display.tms9918.setActive(config.tms9918Active === true);
  writeLcdArrowHint(state.lcdCtrl);
  return state;
}
/**
 * Writes a default arrow-character hint line into the LCD buffer so
 * the user can see that the custom arrow characters are working before
 * any program runs.  Content: "ARROWS: ← → " using the TEC-1G custom
 * character codes.
 */
function writeLcdArrowHint(lcdState) {
  const lcdTest = 'ARROWS: ';
  for (let i = 0; i < lcdTest.length && i < lcdState.lcd.length; i += 1) {
    lcdState.lcd[i] = lcdTest.charCodeAt(i);
  }
  if (lcdState.lcd.length > lcdTest.length) {
    lcdState.lcd[lcdTest.length] = TEC1G_LCD_ARROW_LEFT;
  }
  if (lcdState.lcd.length > lcdTest.length + 1) {
    lcdState.lcd[lcdTest.length + 1] = TEC1G_LCD_SPACE;
  }
  if (lcdState.lcd.length > lcdTest.length + 2) {
    lcdState.lcd[lcdTest.length + 2] = TEC1G_LCD_ARROW_RIGHT;
  }
}
