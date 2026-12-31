/**
 * @fileoverview Z80 ED prefix decoder.
 */

import { cycleCountsEd, parityBits } from './constants.ts';
import { noop, type OpcodeHandler, type OpcodeTable } from './opcode-types.ts';
import type { Context } from './decode-helpers.ts';
import type { Bus, Cpu } from './types.ts';

export type EdHandlerContext = {
  cpu: Cpu;
  cb: Bus;
  edInstructions: OpcodeTable;
};

/**
 * Builds the ED prefix instruction table (extended operations).
 */
export function buildEdInstructions(ctx: Context): OpcodeTable {
  const {
    cpu,
    cb,
    doIn,
    doHlSbc,
    doHlAdc,
    doNeg,
    popWord,
    updateXyFlags,
    doLdi,
    doCpi,
    doIni,
    doOuti,
    doLdd,
    doCpd,
    doInd,
    doOutd,
  } = ctx;

  const out = (value: number) => {
    const port = (cpu.b << 8) | cpu.c;
    cpu.wz = (port + 1) & 0xffff;
    cb.ioWrite(port, value);
  };
  const edInstructions: OpcodeTable = new Array<OpcodeHandler>(256).fill(noop);
  edInstructions[0x40] = (): void => {
    cpu.b = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x41] = (): void => {
    out(cpu.b);
  };
  edInstructions[0x42] = (): void => {
    doHlSbc(cpu.c | (cpu.b << 8));
  };
  edInstructions[0x43] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cb.memWrite(address, cpu.c);
    cb.memWrite((address + 1) & 0xffff, cpu.b);
  };
  edInstructions[0x44] = (): void => {
    doNeg();
  };
  edInstructions[0x45] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x46] = (): void => {
    cpu.imode = 0;
  };
  edInstructions[0x47] = (): void => {
    cpu.i = cpu.a;
  };
  edInstructions[0x48] = (): void => {
    cpu.c = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x49] = (): void => {
    out(cpu.c);
  };
  edInstructions[0x4a] = (): void => {
    doHlAdc(cpu.c | (cpu.b << 8));
  };
  edInstructions[0x4b] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu.c = cb.memRead(address);
    cpu.b = cb.memRead((address + 1) & 0xffff);
  };
  edInstructions[0x4c] = (): void => {
    doNeg();
  };
  edInstructions[0x4d] = (): void => {
    cpu.iff1 = cpu.iff2;
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
  };
  edInstructions[0x4e] = (): void => {
    cpu.imode = 0;
  };
  edInstructions[0x4f] = (): void => {
    cpu.r = cpu.a;
  };
  edInstructions[0x50] = (): void => {
    cpu.d = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x51] = (): void => {
    out(cpu.d);
  };
  edInstructions[0x52] = (): void => {
    doHlSbc(cpu.e | (cpu.d << 8));
  };
  edInstructions[0x53] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cb.memWrite(address, cpu.e);
    cb.memWrite((address + 1) & 0xffff, cpu.d);
  };
  edInstructions[0x54] = (): void => {
    doNeg();
  };
  edInstructions[0x55] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x56] = (): void => {
    cpu.imode = 1;
  };
  const loadSpecial = (byte: number) => {
    cpu.a = byte;
    cpu.flags.S = byte >>> 7;
    cpu.flags.Z = Number(byte === 0);
    cpu.flags.H = cpu.flags.N = 0;
    cpu.flags.P = Number(cpu.iff2);
    updateXyFlags(byte);
  };
  edInstructions[0x57] = () => loadSpecial(cpu.i);
  edInstructions[0x58] = (): void => {
    cpu.e = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x59] = (): void => {
    out(cpu.e);
  };
  edInstructions[0x5a] = (): void => {
    doHlAdc(cpu.e | (cpu.d << 8));
  };
  edInstructions[0x5b] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu.e = cb.memRead(address);
    cpu.d = cb.memRead((address + 1) & 0xffff);
  };
  edInstructions[0x5c] = (): void => {
    doNeg();
  };
  edInstructions[0x5d] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x5e] = (): void => {
    cpu.imode = 2;
  };
  edInstructions[0x5f] = () => loadSpecial(cpu.r);
  edInstructions[0x60] = (): void => {
    cpu.h = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x61] = (): void => {
    out(cpu.h);
  };
  edInstructions[0x62] = (): void => {
    doHlSbc(cpu.l | (cpu.h << 8));
  };
  edInstructions[0x63] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cb.memWrite(address, cpu.l);
    cb.memWrite((address + 1) & 0xffff, cpu.h);
  };
  edInstructions[0x64] = (): void => {
    doNeg();
  };
  edInstructions[0x65] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x66] = (): void => {
    cpu.imode = 0;
  };
  edInstructions[0x67] = (): void => {
    let hlValue = cb.memRead(cpu.l | (cpu.h << 8));
    const temp1 = hlValue & 0x0f;
    const temp2 = cpu.a & 0x0f;
    hlValue = ((hlValue & 0xf0) >>> 4) | (temp2 << 4);
    cpu.a = (cpu.a & 0xf0) | temp1;
    cpu.wz = (((cpu.h << 8) | cpu.l) + 1) & 0xffff;
    cb.memWrite(cpu.l | (cpu.h << 8), hlValue);

    cpu.flags.S = cpu.a & 0x80 ? 1 : 0;
    cpu.flags.Z = cpu.a === 0 ? 1 : 0;
    cpu.flags.H = 0;
    cpu.flags.P = (parityBits[cpu.a] ?? 0) === 1 ? 1 : 0;
    cpu.flags.N = 0;
    updateXyFlags(cpu.a);
  };
  edInstructions[0x68] = (): void => {
    cpu.l = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x69] = (): void => {
    out(cpu.l);
  };
  edInstructions[0x6a] = (): void => {
    doHlAdc(cpu.l | (cpu.h << 8));
  };
  edInstructions[0x6b] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu.l = cb.memRead(address);
    cpu.h = cb.memRead((address + 1) & 0xffff);
  };
  edInstructions[0x6c] = (): void => {
    doNeg();
  };
  edInstructions[0x6d] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x6e] = (): void => {
    cpu.imode = 0;
  };
  edInstructions[0x6f] = (): void => {
    let hlValue = cb.memRead(cpu.l | (cpu.h << 8));
    const temp1 = hlValue & 0xf0;
    const temp2 = cpu.a & 0x0f;
    hlValue = ((hlValue & 0x0f) << 4) | temp2;
    cpu.a = (cpu.a & 0xf0) | (temp1 >>> 4);
    cpu.wz = (((cpu.h << 8) | cpu.l) + 1) & 0xffff;
    cb.memWrite(cpu.l | (cpu.h << 8), hlValue);

    cpu.flags.S = cpu.a & 0x80 ? 1 : 0;
    cpu.flags.Z = cpu.a === 0 ? 1 : 0;
    cpu.flags.H = 0;
    cpu.flags.P = (parityBits[cpu.a] ?? 0) === 1 ? 1 : 0;
    cpu.flags.N = 0;
    updateXyFlags(cpu.a);
  };
  edInstructions[0x70] = (): void => {
    doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x71] = (): void => {
    out(0);
  };
  edInstructions[0x72] = (): void => {
    doHlSbc(cpu.sp);
  };
  edInstructions[0x73] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cb.memWrite(address, cpu.sp & 0xff);
    cb.memWrite((address + 1) & 0xffff, (cpu.sp >>> 8) & 0xff);
  };
  edInstructions[0x74] = (): void => {
    doNeg();
  };
  edInstructions[0x75] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x76] = (): void => {
    cpu.imode = 1;
  };
  edInstructions[0x78] = (): void => {
    cpu.a = doIn((cpu.b << 8) | cpu.c);
  };
  edInstructions[0x79] = (): void => {
    out(cpu.a);
  };
  edInstructions[0x7a] = (): void => {
    doHlAdc(cpu.sp);
  };
  edInstructions[0x7b] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu.sp = cb.memRead(address);
    cpu.sp |= cb.memRead((address + 1) & 0xffff) << 8;
  };
  edInstructions[0x7c] = (): void => {
    doNeg();
  };
  edInstructions[0x7d] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
    cpu.iff1 = cpu.iff2;
  };
  edInstructions[0x7e] = (): void => {
    cpu.imode = 2;
  };
  edInstructions[0xa0] = (): void => {
    doLdi();
  };
  edInstructions[0xa1] = (): void => {
    doCpi();
  };
  edInstructions[0xa2] = (): void => {
    doIni();
  };
  edInstructions[0xa3] = (): void => {
    doOuti();
  };
  edInstructions[0xa8] = (): void => {
    doLdd();
  };
  edInstructions[0xa9] = (): void => {
    doCpd();
  };
  edInstructions[0xaa] = (): void => {
    doInd();
  };
  edInstructions[0xab] = (): void => {
    doOutd();
  };
  edInstructions[0xb0] = (): void => {
    doLdi();
    if (cpu.b || cpu.c) {
      cpu.wz = cpu.pc;
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xb1] = (): void => {
    doCpi();
    if (!cpu.flags.Z && (cpu.b || cpu.c)) {
      cpu.wz = cpu.pc;
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xb2] = (): void => {
    doIni();
    if (cpu.b) {
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xb3] = (): void => {
    doOuti();
    if (cpu.b) {
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xb8] = (): void => {
    doLdd();
    if (cpu.b || cpu.c) {
      cpu.wz = cpu.pc;
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xb9] = (): void => {
    doCpd();
    if (!cpu.flags.Z && (cpu.b || cpu.c)) {
      cpu.wz = cpu.pc;
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xba] = (): void => {
    doInd();
    if (cpu.b) {
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };
  edInstructions[0xbb] = (): void => {
    doOutd();
    if (cpu.b) {
      cpu.cycleCounter += 5;
      cpu.pc = (cpu.pc - 2) & 0xffff;
    }
  };

  return edInstructions;
}

export const buildEdHandler = (ctx: EdHandlerContext): OpcodeHandler => {
  const { cpu, cb, edInstructions } = ctx;

  return (): void => {
    // R is incremented at the start of the second instruction cycle,
    //  before the instruction actually runs.
    // The high bit of R is not affected by this increment,
    //  it can only be changed using the LD R, A instruction.
    cpu.r = (cpu.r & 0x80) | (((cpu.r & 0x7f) + 1) & 0x7f);

    cpu.pc = (cpu.pc + 1) & 0xffff;
    const opcode1 = cb.memRead(cpu.pc);
    const func = edInstructions[opcode1] ?? noop;

    func();
    const edCycles = cycleCountsEd[opcode1] || 8;
    cpu.cycleCounter += edCycles;
  };
};
