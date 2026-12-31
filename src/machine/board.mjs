import { createTec1gInitialState } from './state.mjs';
import { createTec1gIoHandlers } from './io-handlers.mjs';
import { createTec1gLcdController } from './lcd.mjs';
import { createGlcdController } from './glcd.mjs';
import { createTec1gSerialController } from './serial.mjs';
import { decodeSysCtrl } from './sysctrl.mjs';
import { resetTec1gRuntimeState } from './runtime-lifecycle.mjs';
import { maybeCommitSevenSegmentIntensitiesOnIdle } from './panel.mjs';

// Browser painting samples the board independently of the 4 MHz clock.
const repaint = () => {};

export function createBoard(matrixMode, video, onSerialByte) {
  const state = createTec1gInitialState({
    config: { tms9918Active: video, gimpSignal: false },
    matrixMode,
    initialSysCtrl: 0,
    initialSysCtrlDecoded: decodeSysCtrl(0),
    cartridgePresentDefault: false,
  });
  const { display, input, timing } = state;
  const { cycleClock, clockHz } = timing;
  const lcd = createTec1gLcdController(state.lcdCtrl, cycleClock, clockHz, repaint);
  const glcd = createGlcdController(display.glcdCtrl, cycleClock, clockHz, repaint);
  const serial = createTec1gSerialController(cycleClock, clockHz, onSerialByte);
  const ioHandlers = createTec1gIoHandlers({
    state,
    timing,
    lcd,
    glcd,
    serial,
    queueUpdate: repaint,
  });
  return {
    state,
    ioHandlers,
    queueSerial: (bytes) => serial.queueSerial(bytes),
    applyMatrixKey(row, col, pressed) {
      const keys = input.matrixPendingKeyStates;
      if (pressed) keys[row] &= ~(1 << col);
      else keys[row] |= 1 << col;
      input.matrixPendingDirty = true;
    },
    recordCycles(cycles) {
      cycleClock.advance(cycles);
      display.tms9918.advanceCycles(cycles);
      maybeCommitSevenSegmentIntensitiesOnIdle(display.segmentDuty, cycleClock.now(), clockHz);
    },
    resetState() {
      resetTec1gRuntimeState(
        state,
        { matrixMode, sysCtrl: 0, gimpSignal: false, cartridgePresent: false },
        { lcd, glcd, serial },
        repaint,
      );
    },
  };
}
