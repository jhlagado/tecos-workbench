/**
 * @fileoverview Shared Z80 decode helpers.
 */

import { parityBits } from './constants.ts';
import { flagsToByte, pushWord, setFlagsFromByte, updateXYFlags } from './core-helpers.ts';
import {
  doRl as doRlBase,
  doRlc as doRlcBase,
  doRr as doRrBase,
  doRrc as doRrcBase,
  doSla as doSlaBase,
  doSll as doSllBase,
  doSra as doSraBase,
  doSrl as doSrlBase,
} from './rotate.ts';
import type { Bus, Cpu } from './types.ts';

export type Context = { cpu: Cpu; cb: Bus } & ReturnType<typeof buildDecoderHelpers>;

export const buildDecoderHelpers = (cpu: Cpu, cb: Bus) => {
  /**
   * Converts an unsigned byte to a signed offset (-128 to 127).
   * Used for relative jumps and indexed addressing.
   */
  const getSignedOffsetByte = (value: number): number => {
    value &= 0xff;
    if (value & 0x80) {
      value = -((0xff & ~value) + 1);
    }
    return value;
  };

  const getFlagsRegister = (): number => flagsToByte(cpu.flags);

  const getFlagsPrime = (): number => flagsToByte(cpu.flagsPrime);

  const setFlagsPrime = (operand: number): void => {
    setFlagsFromByte(cpu.flagsPrime, operand);
  };

  const updateXyFlags = (result: number): void => {
    updateXYFlags(cpu.flags, result);
  };

  const popWord = (): number => {
    let retval = cb.memRead(cpu.sp) & 0xff;
    cpu.sp = (cpu.sp + 1) & 0xffff;
    retval |= cb.memRead(cpu.sp) << 8;
    cpu.sp = (cpu.sp + 1) & 0xffff;
    return retval;
  };

  // JP and CALL fetch both bytes even when the condition is false.
  const target = () => {
    cpu.wz = cb.memRead((cpu.pc + 1) & 0xffff) | (cb.memRead((cpu.pc + 2) & 0xffff) << 8);
    cpu.pc = (cpu.pc + 2) & 0xffff;
  };

  const doConditionalAbsoluteJump = (condition: boolean) => {
    target();
    if (condition) cpu.pc = (cpu.wz - 1) & 0xffff;
  };

  const doConditionalRelativeJump = (condition: boolean): void => {
    if (condition) {
      cpu.cycleCounter += 5;
      const offset = getSignedOffsetByte(cb.memRead((cpu.pc + 1) & 0xffff));
      cpu.pc = (cpu.pc + offset + 1) & 0xffff;
      cpu.wz = (cpu.pc + 1) & 0xffff;
    } else {
      cpu.pc = (cpu.pc + 1) & 0xffff;
    }
  };

  const doConditionalCall = (condition: boolean, extra = 7) => {
    target();
    if (condition) {
      cpu.cycleCounter += extra;
      pushWord(cpu, cb, (cpu.pc + 1) & 0xffff);
      cpu.pc = (cpu.wz - 1) & 0xffff;
    }
  };

  const doConditionalReturn = (condition: boolean): void => {
    if (condition) {
      cpu.cycleCounter += 6;
      cpu.wz = popWord();
      cpu.pc = (cpu.wz - 1) & 0xffff;
    }
  };

  const doReset = (address: number): void => {
    pushWord(cpu, cb, (cpu.pc + 1) & 0xffff);
    cpu.wz = address;
    cpu.pc = (address - 1) & 0xffff;
  };

  const doAdd = (operand: number): void => {
    const result = cpu.a + operand;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = !(result & 0xff) ? 1 : 0;
    cpu.flags.H = ((operand & 0x0f) + (cpu.a & 0x0f)) & 0x10 ? 1 : 0;
    cpu.flags.P = (cpu.a & 0x80) === (operand & 0x80) && (cpu.a & 0x80) !== (result & 0x80) ? 1 : 0;
    cpu.flags.N = 0;
    cpu.flags.C = result & 0x100 ? 1 : 0;

    cpu.a = result & 0xff;
    updateXyFlags(cpu.a);
  };

  const doAdc = (operand: number): void => {
    const result = cpu.a + operand + cpu.flags.C;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = !(result & 0xff) ? 1 : 0;
    cpu.flags.H = ((operand & 0x0f) + (cpu.a & 0x0f) + cpu.flags.C) & 0x10 ? 1 : 0;
    cpu.flags.P = (cpu.a & 0x80) === (operand & 0x80) && (cpu.a & 0x80) !== (result & 0x80) ? 1 : 0;
    cpu.flags.N = 0;
    cpu.flags.C = result & 0x100 ? 1 : 0;

    cpu.a = result & 0xff;
    updateXyFlags(cpu.a);
  };

  const doSub = (operand: number): void => {
    const result = cpu.a - operand;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = !(result & 0xff) ? 1 : 0;
    cpu.flags.H = ((cpu.a & 0x0f) - (operand & 0x0f)) & 0x10 ? 1 : 0;
    cpu.flags.P = (cpu.a & 0x80) !== (operand & 0x80) && (cpu.a & 0x80) !== (result & 0x80) ? 1 : 0;
    cpu.flags.N = 1;
    cpu.flags.C = result & 0x100 ? 1 : 0;

    cpu.a = result & 0xff;
    updateXyFlags(cpu.a);
  };

  const doSbc = (operand: number): void => {
    const result = cpu.a - operand - cpu.flags.C;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = !(result & 0xff) ? 1 : 0;
    cpu.flags.H = ((cpu.a & 0x0f) - (operand & 0x0f) - cpu.flags.C) & 0x10 ? 1 : 0;
    cpu.flags.P = (cpu.a & 0x80) !== (operand & 0x80) && (cpu.a & 0x80) !== (result & 0x80) ? 1 : 0;
    cpu.flags.N = 1;
    cpu.flags.C = result & 0x100 ? 1 : 0;

    cpu.a = result & 0xff;
    updateXyFlags(cpu.a);
  };

  const doCp = (operand: number): void => {
    const temp = cpu.a;
    doSub(operand);
    cpu.a = temp;
    updateXyFlags(operand);
  };

  const doAnd = (operand: number): void => {
    cpu.a &= operand & 0xff;

    cpu.flags.S = cpu.a & 0x80 ? 1 : 0;
    cpu.flags.Z = !cpu.a ? 1 : 0;
    cpu.flags.H = 1;
    cpu.flags.P = parityBits[cpu.a] ?? 0;
    cpu.flags.N = 0;
    cpu.flags.C = 0;
    updateXyFlags(cpu.a);
  };

  const doOr = (operand: number): void => {
    cpu.a = (operand | cpu.a) & 0xff;

    cpu.flags.S = cpu.a & 0x80 ? 1 : 0;
    cpu.flags.Z = !cpu.a ? 1 : 0;
    cpu.flags.H = 0;
    cpu.flags.P = parityBits[cpu.a] ?? 0;
    cpu.flags.N = 0;
    cpu.flags.C = 0;
    updateXyFlags(cpu.a);
  };

  const doXor = (operand: number): void => {
    cpu.a = (operand ^ cpu.a) & 0xff;

    cpu.flags.S = cpu.a & 0x80 ? 1 : 0;
    cpu.flags.Z = !cpu.a ? 1 : 0;
    cpu.flags.H = 0;
    cpu.flags.P = parityBits[cpu.a] ?? 0;
    cpu.flags.N = 0;
    cpu.flags.C = 0;
    updateXyFlags(cpu.a);
  };

  const doInc = (operand: number): number => {
    let result = operand + 1;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = !(result & 0xff) ? 1 : 0;
    cpu.flags.H = (operand & 0x0f) === 0x0f ? 1 : 0;
    cpu.flags.P = operand === 0x7f ? 1 : 0;
    cpu.flags.N = 0;

    result &= 0xff;
    updateXyFlags(result);

    return result;
  };

  const doDec = (operand: number): number => {
    let result = operand - 1;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = !(result & 0xff) ? 1 : 0;
    cpu.flags.H = (operand & 0x0f) === 0x00 ? 1 : 0;
    cpu.flags.P = operand === 0x80 ? 1 : 0;
    cpu.flags.N = 1;

    result &= 0xff;
    updateXyFlags(result);

    return result;
  };

  const doHlAdd = (operand: number): void => {
    cpu.wz = (((cpu.h << 8) | cpu.l) + 1) & 0xffff;
    // The HL arithmetic instructions are the same as the A ones,
    //  just with twice as many bits happening.
    const hl = cpu.l | (cpu.h << 8);
    const result = hl + operand;

    cpu.flags.N = 0;
    cpu.flags.C = result & 0x10000 ? 1 : 0;
    cpu.flags.H = ((hl & 0x0fff) + (operand & 0x0fff)) & 0x1000 ? 1 : 0;

    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;

    updateXyFlags(cpu.h);
  };

  const doHlAdc = (operand: number): void => {
    cpu.wz = (((cpu.h << 8) | cpu.l) + 1) & 0xffff;
    operand += cpu.flags.C;
    const hl = cpu.l | (cpu.h << 8);
    const result = hl + operand;

    cpu.flags.S = result & 0x8000 ? 1 : 0;
    cpu.flags.Z = !(result & 0xffff) ? 1 : 0;
    cpu.flags.H = ((hl & 0x0fff) + (operand & 0x0fff)) & 0x1000 ? 1 : 0;
    cpu.flags.P = (hl & 0x8000) === (operand & 0x8000) && (result & 0x8000) !== (hl & 0x8000) ? 1 : 0;
    cpu.flags.N = 0;
    cpu.flags.C = result & 0x10000 ? 1 : 0;

    cpu.l = result & 0xff;
    cpu.h = (result >>> 8) & 0xff;

    updateXyFlags(cpu.h);
  };

  const doHlSbc = (operand: number): void => {
    cpu.wz = (((cpu.h << 8) | cpu.l) + 1) & 0xffff;
    operand += cpu.flags.C;
    const hl = cpu.l | (cpu.h << 8);
    const result = hl - operand;

    cpu.flags.S = result & 0x8000 ? 1 : 0;
    cpu.flags.Z = !(result & 0xffff) ? 1 : 0;
    cpu.flags.H = ((hl & 0x0fff) - (operand & 0x0fff)) & 0x1000 ? 1 : 0;
    cpu.flags.P = (hl & 0x8000) !== (operand & 0x8000) && (result & 0x8000) !== (hl & 0x8000) ? 1 : 0;
    cpu.flags.N = 1;
    cpu.flags.C = result & 0x10000 ? 1 : 0;

    cpu.l = result & 0xff;
    cpu.h = (result >>> 8) & 0xff;

    updateXyFlags(cpu.h);
  };

  const doIn = (port: number): number => {
    cpu.wz = (port + 1) & 0xffff;
    const result = cb.ioRead(port) & 0xff;

    cpu.flags.S = result & 0x80 ? 1 : 0;
    cpu.flags.Z = result === 0 ? 1 : 0;
    cpu.flags.H = 0;
    cpu.flags.P = (parityBits[result] ?? 0) === 1 ? 1 : 0;
    cpu.flags.N = 0;
    updateXyFlags(result);

    return result;
  };

  const doNeg = (): void => {
    if (cpu.a !== 0x80) {
      cpu.a = getSignedOffsetByte(cpu.a);
      cpu.a = -cpu.a & 0xff;
    }

    cpu.flags.S = cpu.a & 0x80 ? 1 : 0;
    cpu.flags.Z = !cpu.a ? 1 : 0;
    cpu.flags.H = (-cpu.a & 0x0f) > 0 ? 1 : 0;
    cpu.flags.P = cpu.a === 0x80 ? 1 : 0;
    cpu.flags.N = 1;
    cpu.flags.C = cpu.a ? 1 : 0;
    updateXyFlags(cpu.a);
  };

  const doLdi = (): void => {
    const readValue = cb.memRead(cpu.l | (cpu.h << 8));
    cb.memWrite(cpu.e | (cpu.d << 8), readValue);

    let result = (cpu.e | (cpu.d << 8)) + 1;
    cpu.e = result & 0xff;
    cpu.d = (result & 0xff00) >>> 8;
    result = (cpu.l | (cpu.h << 8)) + 1;
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
    result = (cpu.c | (cpu.b << 8)) - 1;
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;

    cpu.flags.H = 0;
    cpu.flags.P = cpu.c || cpu.b ? 1 : 0;
    cpu.flags.N = 0;
    cpu.flags.Y = ((cpu.a + readValue) & 0x02) >>> 1;
    cpu.flags.X = ((cpu.a + readValue) & 0x08) >>> 3;
  };

  const doCpi = (): void => {
    cpu.wz = (cpu.wz + 1) & 0xffff;
    const tempCarry = cpu.flags.C;
    const readValue = cb.memRead(cpu.l | (cpu.h << 8));
    doCp(readValue);
    cpu.flags.C = tempCarry;
    cpu.flags.Y = ((cpu.a - readValue - cpu.flags.H) & 0x02) >>> 1;
    cpu.flags.X = ((cpu.a - readValue - cpu.flags.H) & 0x08) >>> 3;

    let result = (cpu.l | (cpu.h << 8)) + 1;
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
    result = (cpu.c | (cpu.b << 8)) - 1;
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;

    cpu.flags.P = result ? 1 : 0;
  };

  // IN samples BC before decrementing B, OUT presents the decremented B.
  const blockIo = (input: boolean, direction: number) => {
    const address = (cpu.h << 8) | cpu.l;
    const byte = input ? cb.ioRead((cpu.b << 8) | cpu.c) : cb.memRead(address);
    cpu.b = (cpu.b - 1) & 0xff;
    cpu.wz = ((((input ? cpu.b + 1 : cpu.b) << 8) | cpu.c) + direction) & 0xffff;
    if (input) cb.memWrite(address, byte);
    else cb.ioWrite((cpu.b << 8) | cpu.c, byte);
    const next = (address + direction) & 0xffff;
    cpu.h = next >>> 8;
    cpu.l = next & 0xff;
    const sum = byte + (input ? (cpu.c + direction) & 0xff : cpu.l);
    cpu.flags.S = cpu.b >>> 7;
    cpu.flags.Z = Number(cpu.b === 0);
    cpu.flags.H = cpu.flags.C = sum >>> 8;
    cpu.flags.N = byte >>> 7;
    cpu.flags.P = parityBits[(sum & 7) ^ cpu.b];
    updateXyFlags(cpu.b);
  };
  const doIni = () => blockIo(true, 1);
  const doInd = () => blockIo(true, -1);
  const doOuti = () => blockIo(false, 1);
  const doOutd = () => blockIo(false, -1);

  const doLdd = (): void => {
    cpu.flags.N = 0;
    cpu.flags.H = 0;

    const readValue = cb.memRead(cpu.l | (cpu.h << 8));
    cb.memWrite(cpu.e | (cpu.d << 8), readValue);

    let result = (cpu.e | (cpu.d << 8)) - 1;
    cpu.e = result & 0xff;
    cpu.d = (result & 0xff00) >>> 8;
    result = (cpu.l | (cpu.h << 8)) - 1;
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
    result = (cpu.c | (cpu.b << 8)) - 1;
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;

    cpu.flags.P = cpu.c || cpu.b ? 1 : 0;
    cpu.flags.Y = ((cpu.a + readValue) & 0x02) >>> 1;
    cpu.flags.X = ((cpu.a + readValue) & 0x08) >>> 3;
  };

  const doCpd = (): void => {
    cpu.wz = (cpu.wz - 1) & 0xffff;
    const tempCarry = cpu.flags.C;
    const readValue = cb.memRead(cpu.l | (cpu.h << 8));
    doCp(readValue);
    cpu.flags.C = tempCarry;
    cpu.flags.Y = ((cpu.a - readValue - cpu.flags.H) & 0x02) >>> 1;
    cpu.flags.X = ((cpu.a - readValue - cpu.flags.H) & 0x08) >>> 3;

    let result = (cpu.l | (cpu.h << 8)) - 1;
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
    result = (cpu.c | (cpu.b << 8)) - 1;
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;

    cpu.flags.P = result ? 1 : 0;
  };

  const doRlc = (operand: number): number => doRlcBase(cpu, operand);

  const doRrc = (operand: number): number => doRrcBase(cpu, operand);

  const doRl = (operand: number): number => doRlBase(cpu, operand);

  const doRr = (operand: number): number => doRrBase(cpu, operand);

  const doSla = (operand: number): number => doSlaBase(cpu, operand);

  const doSra = (operand: number): number => doSraBase(cpu, operand);

  const doSll = (operand: number): number => doSllBase(cpu, operand);

  const doSrl = (operand: number): number => doSrlBase(cpu, operand);

  return {
    getSignedOffsetByte,
    getFlagsRegister,
    getFlagsPrime,
    setFlagsPrime,
    updateXyFlags,
    popWord,
    doConditionalAbsoluteJump,
    doConditionalRelativeJump,
    doConditionalCall,
    doConditionalReturn,
    doReset,
    doAdd,
    doAdc,
    doSub,
    doSbc,
    doCp,
    doAnd,
    doOr,
    doXor,
    doInc,
    doDec,
    doHlAdd,
    doHlAdc,
    doHlSbc,
    doIn,
    doNeg,
    doLdi,
    doCpi,
    doIni,
    doOuti,
    doLdd,
    doCpd,
    doInd,
    doOutd,
    doRlc,
    doRrc,
    doRl,
    doRr,
    doSla,
    doSra,
    doSll,
    doSrl,
  };
};
