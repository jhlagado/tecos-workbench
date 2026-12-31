/**
 * @fileoverview Z80 CB prefix decoder.
 */

import { cycleCountsCb } from './constants.ts';
import type { OpcodeHandler } from './opcode-types.ts';
import type { Context } from './decode-helpers.ts';

import { updateXYFlags } from './core-helpers.ts';

export function buildCbHandler(ctx: Context, index?: 'ix' | 'iy'): OpcodeHandler {
  const { cpu, cb, doRlc, doRrc, doRl, doRr, doSla, doSra, doSll, doSrl } = ctx;
  const shifts = [doRlc, doRrc, doRl, doRr, doSla, doSra, doSll, doSrl];
  const registers = ['b', 'c', 'd', 'e', 'h', 'l', null, 'a'] as const;
  return () => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = (cpu.h << 8) | cpu.l;
    if (index) {
      const displacement = (cb.memRead(cpu.pc) << 24) >> 24;
      address = cpu.wz = (cpu[index] + displacement) & 0xffff;
      cpu.pc = (cpu.pc + 1) & 0xffff;
    } else {
      cpu.r = (cpu.r & 0x80) | ((cpu.r + 1) & 0x7f);
    }
    const opcode = cb.memRead(cpu.pc);
    const reg = registers[opcode & 7];
    const bit = (opcode >> 3) & 7;
    const group = opcode >> 6;
    const value = reg && !index ? cpu[reg] : cb.memRead(address);
    cpu.cycleCounter += index ? (group === 1 ? 20 : 23) : cycleCountsCb[opcode];
    if (group === 1) {
      cpu.flags.Z = cpu.flags.P = Number(!(value & (1 << bit)));
      cpu.flags.S = Number(bit === 7 && !cpu.flags.Z);
      cpu.flags.N = 0;
      cpu.flags.H = 1;
      // Memory BIT takes X and Y from the internal address latch.
      updateXYFlags(cpu.flags, index || !reg ? cpu.wz >>> 8 : value);
      return;
    }
    const result = group === 0 ? shifts[bit](value) : group === 2 ? value & ~(1 << bit) : value | (1 << bit);
    if (index || !reg) cb.memWrite(address, result);
    if (reg) cpu[reg] = result;
  };
}
