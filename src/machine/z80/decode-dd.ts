/**
 * @fileoverview Z80 DD prefix decoder.
 */

import { cycleCountsDd } from './constants.ts';
import { pushWord, updateXYFlags } from './core-helpers.ts';
import { noop, type OpcodeHandler, type OpcodeTable } from './opcode-types.ts';
import { buildCbHandler } from './decode-cb.ts';
import type { Context } from './decode-helpers.ts';

/**
 * Builds the DD prefix instruction table (IX operations).
 */
export function buildDdInstructions(ctx: Context, index: 'ix' | 'iy'): OpcodeTable {
  const {
    cpu,
    cb,
    getSignedOffsetByte,
    doInc,
    doDec,
    doAdd,
    doAdc,
    doSub,
    doSbc,
    doAnd,
    doXor,
    doOr,
    doCp,
    popWord,
  } = ctx;

  const doIxAdd = (operand: number) => {
    const old = cpu[index];
    cpu.wz = (old + 1) & 0xffff;
    const sum = old + operand;
    cpu.flags.N = 0;
    cpu.flags.C = sum >>> 16;
    cpu.flags.H = ((old ^ operand ^ sum) >>> 12) & 1;
    updateXYFlags(cpu.flags, sum >>> 8);
    cpu[index] = sum & 0xffff;
  };

  const ddInstructions: OpcodeTable = new Array<OpcodeHandler>(256).fill(noop);
  // 0x09 : ADD IX, BC
  ddInstructions[0x09] = (): void => {
    doIxAdd(cpu.c | (cpu.b << 8));
  };
  // 0x19 : ADD IX, DE
  ddInstructions[0x19] = (): void => {
    doIxAdd(cpu.e | (cpu.d << 8));
  };
  // 0x21 : LD IX, nn
  ddInstructions[0x21] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu[index] = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu[index] |= cb.memRead(cpu.pc) << 8;
  };
  // 0x22 : LD (nn), IX
  ddInstructions[0x22] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cb.memWrite(address, cpu[index] & 0xff);
    cb.memWrite((address + 1) & 0xffff, (cpu[index] >>> 8) & 0xff);
  };
  // 0x23 : INC IX
  ddInstructions[0x23] = (): void => {
    cpu[index] = (cpu[index] + 1) & 0xffff;
  };
  // 0x24 : INC IXH (Undocumented)
  ddInstructions[0x24] = (): void => {
    cpu[index] = (doInc(cpu[index] >>> 8) << 8) | (cpu[index] & 0xff);
  };
  // 0x25 : DEC IXH (Undocumented)
  ddInstructions[0x25] = (): void => {
    cpu[index] = (doDec(cpu[index] >>> 8) << 8) | (cpu[index] & 0xff);
  };
  // 0x26 : LD IXH, n (Undocumented)
  ddInstructions[0x26] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu[index] = (cb.memRead(cpu.pc) << 8) | (cpu[index] & 0xff);
  };
  // 0x29 : ADD IX, IX
  ddInstructions[0x29] = (): void => {
    doIxAdd(cpu[index]);
  };
  // 0x2a : LD IX, (nn)
  ddInstructions[0x2a] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu[index] = cb.memRead(address);
    cpu[index] |= cb.memRead((address + 1) & 0xffff) << 8;
  };
  // 0x2b : DEC IX
  ddInstructions[0x2b] = (): void => {
    cpu[index] = (cpu[index] - 1) & 0xffff;
  };
  // 0x2c : INC IXL (Undocumented)
  ddInstructions[0x2c] = (): void => {
    cpu[index] = doInc(cpu[index] & 0xff) | (cpu[index] & 0xff00);
  };
  // 0x2d : DEC IXL (Undocumented)
  ddInstructions[0x2d] = (): void => {
    cpu[index] = doDec(cpu[index] & 0xff) | (cpu[index] & 0xff00);
  };
  // 0x2e : LD IXL, n (Undocumented)
  ddInstructions[0x2e] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu[index] = (cb.memRead(cpu.pc) & 0xff) | (cpu[index] & 0xff00);
  };
  function indexedAddress() {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    const displacement = getSignedOffsetByte(cb.memRead(cpu.pc));
    cpu.wz = (cpu[index] + displacement) & 0xffff;
    return cpu.wz;
  }

  ddInstructions[0x34] = () => {
    const address = indexedAddress();
    cb.memWrite(address, doInc(cb.memRead(address)));
  };
  ddInstructions[0x35] = () => {
    const address = indexedAddress();
    cb.memWrite(address, doDec(cb.memRead(address)));
  };
  ddInstructions[0x36] = () => {
    const address = indexedAddress();
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cb.memWrite(address, cb.memRead(cpu.pc));
  };

  ddInstructions[0x39] = () => doIxAdd(cpu.sp);

  // With a displacement H and L refer to the ordinary registers.
  // Without one they select the high or low byte of the index register.
  const regs = ['b', 'c', 'd', 'e', 'h', 'l', null, 'a'] as const;
  const alu = [doAdd, doAdc, doSub, doSbc, doAnd, doXor, doOr, doCp];
  for (let opcode = 0x40; opcode < 0xc0; opcode++) {
    const src = opcode & 7;
    const dst = (opcode >> 3) & 7;
    const load = opcode < 0x80;
    if (opcode === 0x76 || !cycleCountsDd[opcode]) continue;
    const source = regs[src];
    const dest = regs[dst];
    ddInstructions[opcode] = () => {
      if (load && !dest && source) {
        cb.memWrite(indexedAddress(), cpu[source]);
        return;
      }
      const value = !source
        ? cb.memRead(indexedAddress())
        : src === 4
          ? cpu[index] >>> 8
          : src === 5
            ? cpu[index] & 0xff
            : cpu[source];
      if (!load) alu[dst](value);
      else if (!source && dest) cpu[dest] = value;
      else if (dst === 4) cpu[index] = (value << 8) | (cpu[index] & 0xff);
      else if (dst === 5) cpu[index] = (cpu[index] & 0xff00) | value;
      else if (dest) cpu[dest] = value;
    };
  }

  ddInstructions[0xcb] = buildCbHandler(ctx, index);
  // 0xe1 : POP IX
  ddInstructions[0xe1] = (): void => {
    cpu[index] = popWord();
  };
  // 0xe3 : EX (SP), IX
  ddInstructions[0xe3] = (): void => {
    const temp = cpu[index];
    cpu[index] = cb.memRead(cpu.sp);
    cpu[index] |= cb.memRead((cpu.sp + 1) & 0xffff) << 8;
    cpu.wz = cpu[index];
    cb.memWrite(cpu.sp, temp & 0xff);
    cb.memWrite((cpu.sp + 1) & 0xffff, (temp >>> 8) & 0xff);
  };
  // 0xe5 : PUSH IX
  ddInstructions[0xe5] = (): void => {
    pushWord(cpu, cb, cpu[index]);
  };
  // 0xe9 : JP (IX)
  ddInstructions[0xe9] = (): void => {
    cpu.pc = (cpu[index] - 1) & 0xffff;
  };
  // 0xf9 : LD SP, IX
  ddInstructions[0xf9] = (): void => {
    cpu.sp = cpu[index];
  };

  return ddInstructions;
}
