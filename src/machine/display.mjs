import { readSevenSegmentIntensities } from './panel.mjs';
/**
 * Sample the panel and displays for the next browser paint.
 * @param state - Current TEC-1G runtime state.
 * @returns Snapshot payload for the UI.
 */
export function displayState(state) {
  const { display, input, audio, lcdCtrl, timing, system } = state;

  const payload = {
    digits: [...display.digits],
    segmentIntensities: readSevenSegmentIntensities(display.segmentDuty),
    segmentClockHz: timing.clockHz,
    matrix: [...display.ledMatrixRedRows],
    matrixGreen: [...display.ledMatrixGreenRows],
    matrixBlue: [...display.ledMatrixBlueRows],
    matrixClockHz: timing.clockHz,
    matrixMode: input.matrixModeEnabled,
    glcd: Array.from(display.glcdCtrl.glcd),
    tms9918: display.tms9918,
    glcdDdram: Array.from(display.glcdCtrl.glcdDdram),
    glcdState: {
      displayOn: display.glcdCtrl.glcdDisplayOn,
      graphicsOn: display.glcdCtrl.glcdGraphics,
      cursorOn: display.glcdCtrl.glcdCursorOn,
      cursorBlink: display.glcdCtrl.glcdCursorBlink,
      blinkVisible: display.glcdCtrl.glcdBlinkVisible,
      ddramAddr: display.glcdCtrl.glcdDdramAddr,
      ddramPhase: display.glcdCtrl.glcdDdramPhase,
      textShift: display.glcdCtrl.glcdTextShift,
      scroll: display.glcdCtrl.glcdScroll,
      reverseMask: display.glcdCtrl.glcdReverseMask,
    },
    sysCtrl: system.sysCtrl,
    bankA14: system.bankA14,
    capsLock: system.capsLock,
    lcdState: {
      displayOn: lcdCtrl.lcdDisplayOn,
      cursorOn: lcdCtrl.lcdCursorOn,
      cursorBlink: lcdCtrl.lcdCursorBlink,
      cursorAddr: lcdCtrl.lcdAddr,
      displayShift: lcdCtrl.lcdDisplayShift,
    },
    lcdCgram: Array.from(lcdCtrl.lcdCgram),
    speaker: audio.speaker ? 1 : 0,
    speedMode: timing.speedMode,
    lcd: [...lcdCtrl.lcd],
    speakerHz: audio.speakerHz,
  };
  if (display.matrixScanCycles.length > 0) {
    payload.matrixScanCycles = display.matrixScanCycles.map((cycle) => ({
      ...cycle,
      rows: cycle.rows.map((row) => ({ ...row })),
    }));
  }
  if (display.segmentDuty.scanCycles.length > 0) {
    payload.segmentScanCycles = display.segmentDuty.scanCycles.map((cycle) => ({
      ...cycle,
      phases: cycle.phases.map((phase) => ({ ...phase })),
    }));
  }
  if (display.segmentDuty.scanDroppedCycles > 0) {
    payload.segmentDroppedScanCycles = display.segmentDuty.scanDroppedCycles;
  }
  if (display.segmentDuty.scanStopped) {
    payload.segmentScanStopped = true;
  }
  if (display.matrixDroppedScanCycles > 0) {
    payload.matrixDroppedScanCycles = display.matrixDroppedScanCycles;
  }
  return payload;
}
