// Instruction-level Z80. The board supplies the bus and samples /INT at
// instruction boundaries. It advances its own devices by the returned T states.
import type { Bus, Cpu } from './types.ts';
import { pushWord, setFlagsRegister } from './core-helpers.ts';
import { buildDecoderHelpers } from './decode-helpers.ts';
import { buildPrimaryInstructions } from './decode-primary.ts';
import { buildCbHandler } from './decode-cb.ts';
import { buildDdInstructions } from './decode-dd.ts';
import { buildEdInstructions, buildEdHandler } from './decode-ed.ts';
import { cycleCountsDd } from './constants.ts';
import { noop } from './opcode-types.ts';

function initialState(): Cpu {
  const flags = { S: 0, Z: 0, Y: 0, H: 0, X: 0, P: 0, N: 0, C: 0 };
  return {
    a: 0,
    b: 0,
    c: 0,
    d: 0,
    e: 0,
    h: 0,
    l: 0,
    flags,
    aPrime: 0,
    bPrime: 0,
    cPrime: 0,
    dPrime: 0,
    ePrime: 0,
    hPrime: 0,
    lPrime: 0,
    flagsPrime: { ...flags },
    ix: 0,
    iy: 0,
    sp: 0xffff,
    pc: 0,
    wz: 0xffff,
    i: 0,
    r: 0,
    iff1: false,
    iff2: false,
    imode: 0,
    afterEi: false,
    halted: false,
    cycleCounter: 0,
  };
}

function refresh(cpu: Cpu) {
  cpu.r = (cpu.r & 0x80) | ((cpu.r + 1) & 0x7f);
}

function decoder(cpu: Cpu, cb: Bus) {
  const context = { cpu, cb, ...buildDecoderHelpers(cpu, cb) };
  const primary = buildPrimaryInstructions({
    ...context,
    pushWord,
    setFlagsRegister,
    cbHandler: buildCbHandler(context),
    edHandler: buildEdHandler({ cpu, cb, edInstructions: buildEdInstructions(context) }),
  });
  const ix = buildDdInstructions(context, 'ix');
  const iy = buildDdInstructions(context, 'iy');

  return (opcode: number) => {
    while (opcode === 0xdd || opcode === 0xfd) {
      const table = opcode === 0xdd ? ix : iy;
      cpu.pc = (cpu.pc + 1) & 0xffff;
      refresh(cpu);
      opcode = cb.memRead(cpu.pc);
      const handler = table[opcode];
      if (handler !== noop) {
        handler();
        cpu.cycleCounter += cycleCountsDd[opcode];
        return;
      }
      // Unaffected instructions ignore the prefix. The last index prefix wins.
      cpu.cycleCounter += 4;
      if (cpu.cycleCounter >= 4 * 65536) throw new Error('Z80 address space contains only index prefixes');
    }
    primary(opcode);
  };
}

export class Z80 {
  readonly state = initialState();
  readonly #bus: Bus;
  readonly #decode: (opcode: number) => void;

  constructor(bus: Bus) {
    this.#bus = bus;
    this.#decode = decoder(this.state, bus);
  }

  reset() {
    Object.assign(this.state, initialState());
  }

  get acceptsInterrupt() {
    return this.state.iff1 && !this.state.afterEi;
  }

  step(intAsserted = false, data = 0xff): number {
    const s = this.state;
    refresh(s);
    if (intAsserted && this.acceptsInterrupt) {
      s.halted = s.iff1 = s.iff2 = false;
      if (s.imode === 0) {
        // The device supplied the opcode. Only operands consume memory at PC.
        s.pc = (s.pc - 1) & 0xffff;
        return this.#execute(data) + 2;
      }
      pushWord(s, this.#bus, s.pc);
      if (s.imode === 1) {
        s.pc = s.wz = 0x38;
        return 13;
      }
      const vector = (s.i << 8) | data;
      s.pc = s.wz = this.#bus.memRead(vector) | (this.#bus.memRead((vector + 1) & 0xffff) << 8);
      return 19;
    }
    if (s.halted) return 4;
    s.afterEi = false;
    return this.#execute(this.#bus.memRead(s.pc));
  }

  #execute(opcode: number) {
    const s = this.state;
    s.cycleCounter = 0;
    this.#decode(opcode);
    s.pc = (s.pc + 1) & 0xffff;
    return s.cycleCounter;
  }
}
