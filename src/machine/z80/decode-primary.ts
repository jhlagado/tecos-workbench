import { cycleCounts, parityBits } from './constants.ts';
import { noop, type OpcodeHandler, type OpcodeTable } from './opcode-types.ts';
import type { Context } from './decode-helpers.ts';
import type { Bus, Cpu } from './types.ts';

type PrimaryInstructionContext = Context & {
  pushWord: (cpu: Cpu, cb: Bus, value: number) => void;
  setFlagsRegister: (cpu: Cpu, operand: number) => void;
  cbHandler: OpcodeHandler;
  edHandler: OpcodeHandler;
};

export const buildPrimaryInstructions = (ctx: PrimaryInstructionContext) => {
  const {
    cpu,
    cb,
    pushWord,
    setFlagsRegister,
    getFlagsRegister,
    getFlagsPrime,
    setFlagsPrime,
    updateXyFlags,
    getSignedOffsetByte,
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
    doAnd,
    doXor,
    doOr,
    doCp,
    doInc,
    doDec,
    doHlAdd,
    doRlc,
    doRrc,
    doRl,
    doRr,
    cbHandler,
    edHandler,
  } = ctx;
  // MAIN INSTRUCTION TABLE (PRIMARY OPCODES 0x00-0xFF)
  // This table contains implementations for instructions that aren't decoded
  // directly (8-bit register loads 0x40-0x7F and ALU 0x80-0xBF are handled
  // by the register/ALU decoder at the end of this function).
  const instructions: OpcodeTable = new Array<OpcodeHandler>(256).fill(noop);

  // 0x00-0x3F: LOAD / EXCHANGE / ROTATE / RELATIVE CONTROL FLOW

  // 0x00 : NOP
  instructions[0x00] = (): void => {
    // do nothing
  };
  // 0x01 : LD BC, nn
  instructions[0x01] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.c = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.b = cb.memRead(cpu.pc);
  };
  // 0x02 : LD (BC), A
  instructions[0x02] = (): void => {
    cpu.wz = (cpu.a << 8) | ((cpu.c + 1) & 0xff);
    cb.memWrite(cpu.c | (cpu.b << 8), cpu.a);
  };
  // 0x03 : INC BC
  instructions[0x03] = (): void => {
    let result = cpu.c | (cpu.b << 8);
    result += 1;
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;
  };
  // 0x04 : INC B
  instructions[0x04] = (): void => {
    cpu.b = doInc(cpu.b);
  };
  // 0x05 : DEC B
  instructions[0x05] = (): void => {
    cpu.b = doDec(cpu.b);
  };
  // 0x06 : LD B, n
  instructions[0x06] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.b = cb.memRead(cpu.pc);
  };
  // 0x07 : RLCA
  instructions[0x07] = (): void => {
    // This instruction is implemented as a special case of the
    //  more general Z80-specific RLC instruction.
    // Specifially, RLCA is a version of RLC A that affects fewer flags.
    // The same applies to RRCA, RLA, and RRA.
    const tempS = cpu.flags.S;
    const tempZ = cpu.flags.Z;
    const tempP = cpu.flags.P;
    cpu.a = doRlc(cpu.a);
    cpu.flags.S = tempS;
    cpu.flags.Z = tempZ;
    cpu.flags.P = tempP;
  };
  // 0x08 : EX AF, AF'
  instructions[0x08] = (): void => {
    let temp = cpu.a;
    cpu.a = cpu.aPrime;
    cpu.aPrime = temp;

    temp = getFlagsRegister();
    setFlagsRegister(cpu, getFlagsPrime());
    setFlagsPrime(temp);
  };
  // 0x09 : ADD HL, BC
  instructions[0x09] = (): void => {
    doHlAdd(cpu.c | (cpu.b << 8));
  };
  // 0x0a : LD A, (BC)
  instructions[0x0a] = (): void => {
    cpu.wz = ((cpu.c | (cpu.b << 8)) + 1) & 0xffff;
    cpu.a = cb.memRead(cpu.c | (cpu.b << 8));
  };
  // 0x0b : DEC BC
  instructions[0x0b] = (): void => {
    let result = cpu.c | (cpu.b << 8);
    result -= 1;
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;
  };
  // 0x0c : INC C
  instructions[0x0c] = (): void => {
    cpu.c = doInc(cpu.c);
  };
  // 0x0d : DEC C
  instructions[0x0d] = (): void => {
    cpu.c = doDec(cpu.c);
  };
  // 0x0e : LD C, n
  instructions[0x0e] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.c = cb.memRead(cpu.pc);
  };
  // 0x0f : RRCA
  instructions[0x0f] = (): void => {
    const tempS = cpu.flags.S;
    const tempZ = cpu.flags.Z;
    const tempP = cpu.flags.P;
    cpu.a = doRrc(cpu.a);
    cpu.flags.S = tempS;
    cpu.flags.Z = tempZ;
    cpu.flags.P = tempP;
  };
  // 0x10 : DJNZ nn
  instructions[0x10] = (): void => {
    cpu.b = (cpu.b - 1) & 0xff;
    doConditionalRelativeJump(cpu.b !== 0);
  };
  // 0x11 : LD DE, nn
  instructions[0x11] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.e = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.d = cb.memRead(cpu.pc);
  };
  // 0x12 : LD (DE), A
  instructions[0x12] = (): void => {
    cpu.wz = (cpu.a << 8) | ((cpu.e + 1) & 0xff);
    cb.memWrite(cpu.e | (cpu.d << 8), cpu.a);
  };
  // 0x13 : INC DE
  instructions[0x13] = (): void => {
    let result = cpu.e | (cpu.d << 8);
    result += 1;
    cpu.e = result & 0xff;
    cpu.d = (result & 0xff00) >>> 8;
  };
  // 0x14 : INC D
  instructions[0x14] = (): void => {
    cpu.d = doInc(cpu.d);
  };
  // 0x15 : DEC D
  instructions[0x15] = (): void => {
    cpu.d = doDec(cpu.d);
  };
  // 0x16 : LD D, n
  instructions[0x16] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.d = cb.memRead(cpu.pc);
  };
  // 0x17 : RLA
  instructions[0x17] = (): void => {
    const tempS = cpu.flags.S;
    const tempZ = cpu.flags.Z;
    const tempP = cpu.flags.P;
    cpu.a = doRl(cpu.a);
    cpu.flags.S = tempS;
    cpu.flags.Z = tempZ;
    cpu.flags.P = tempP;
  };
  // 0x18 : JR n
  instructions[0x18] = (): void => {
    const offset = getSignedOffsetByte(cb.memRead((cpu.pc + 1) & 0xffff));
    cpu.pc = (cpu.pc + offset + 1) & 0xffff;
    cpu.wz = (cpu.pc + 1) & 0xffff;
  };
  // 0x19 : ADD HL, DE
  instructions[0x19] = (): void => {
    doHlAdd(cpu.e | (cpu.d << 8));
  };
  // 0x1a : LD A, (DE)
  instructions[0x1a] = (): void => {
    cpu.wz = ((cpu.e | (cpu.d << 8)) + 1) & 0xffff;
    cpu.a = cb.memRead(cpu.e | (cpu.d << 8));
  };
  // 0x1b : DEC DE
  instructions[0x1b] = (): void => {
    let result = cpu.e | (cpu.d << 8);
    result -= 1;
    cpu.e = result & 0xff;
    cpu.d = (result & 0xff00) >>> 8;
  };
  // 0x1c : INC E
  instructions[0x1c] = (): void => {
    cpu.e = doInc(cpu.e);
  };
  // 0x1d : DEC E
  instructions[0x1d] = (): void => {
    cpu.e = doDec(cpu.e);
  };
  // 0x1e : LD E, n
  instructions[0x1e] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.e = cb.memRead(cpu.pc);
  };
  // 0x1f : RRA
  instructions[0x1f] = (): void => {
    const tempS = cpu.flags.S;
    const tempZ = cpu.flags.Z;
    const tempP = cpu.flags.P;
    cpu.a = doRr(cpu.a);
    cpu.flags.S = tempS;
    cpu.flags.Z = tempZ;
    cpu.flags.P = tempP;
  };
  // 0x20 : JR NZ, n
  instructions[0x20] = (): void => {
    doConditionalRelativeJump(!cpu.flags.Z);
  };
  // 0x21 : LD HL, nn
  instructions[0x21] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.l = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.h = cb.memRead(cpu.pc);
  };
  // 0x22 : LD (nn), HL
  instructions[0x22] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cb.memWrite(address, cpu.l);
    cb.memWrite((address + 1) & 0xffff, cpu.h);
  };
  // 0x23 : INC HL
  instructions[0x23] = (): void => {
    let result = cpu.l | (cpu.h << 8);
    result += 1;
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
  };
  // 0x24 : INC H
  instructions[0x24] = (): void => {
    cpu.h = doInc(cpu.h);
  };
  // 0x25 : DEC H
  instructions[0x25] = (): void => {
    cpu.h = doDec(cpu.h);
  };
  // 0x26 : LD H, n
  instructions[0x26] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.h = cb.memRead(cpu.pc);
  };
  // 0x27 : DAA
  instructions[0x27] = (): void => {
    let temp = cpu.a;
    if (!cpu.flags.N) {
      if (cpu.flags.H || (cpu.a & 0x0f) > 9) {
        temp += 0x06;
      }
      if (cpu.flags.C || cpu.a > 0x99) {
        temp += 0x60;
      }
    } else {
      if (cpu.flags.H || (cpu.a & 0x0f) > 9) {
        temp -= 0x06;
      }
      if (cpu.flags.C || cpu.a > 0x99) {
        temp -= 0x60;
      }
    }

    cpu.flags.S = temp & 0x80 ? 1 : 0;
    cpu.flags.Z = !(temp & 0xff) ? 1 : 0;
    cpu.flags.H = (cpu.a & 0x10) ^ (temp & 0x10) ? 1 : 0;
    cpu.flags.P = parityBits[temp & 0xff] ?? 0;
    // DAA never clears the carry flag if it was already set,
    //  but it is able to set the carry flag if it was clear.
    // Don't ask me, I don't know.
    // Note also that we check for a BCD carry, instead of the usual.
    cpu.flags.C = cpu.flags.C || cpu.a > 0x99 ? 1 : 0;

    cpu.a = temp & 0xff;

    updateXyFlags(cpu.a);
  };
  // 0x28 : JR Z, n
  instructions[0x28] = (): void => {
    doConditionalRelativeJump(!!cpu.flags.Z);
  };
  // 0x29 : ADD HL, HL
  instructions[0x29] = (): void => {
    doHlAdd(cpu.l | (cpu.h << 8));
  };
  // 0x2a : LD HL, (nn)
  instructions[0x2a] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu.l = cb.memRead(address);
    cpu.h = cb.memRead((address + 1) & 0xffff);
  };
  // 0x2b : DEC HL
  instructions[0x2b] = (): void => {
    let result = cpu.l | (cpu.h << 8);
    result -= 1;
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
  };
  // 0x2c : INC L
  instructions[0x2c] = (): void => {
    cpu.l = doInc(cpu.l);
  };
  // 0x2d : DEC L
  instructions[0x2d] = (): void => {
    cpu.l = doDec(cpu.l);
  };
  // 0x2e : LD L, n
  instructions[0x2e] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cpu.l = cb.memRead(cpu.pc);
  };
  // 0x2f : CPL
  instructions[0x2f] = (): void => {
    cpu.a = ~cpu.a & 0xff;
    cpu.flags.N = 1;
    cpu.flags.H = 1;
    updateXyFlags(cpu.a);
  };
  // 0x30 : JR NC, n
  instructions[0x30] = (): void => {
    doConditionalRelativeJump(!cpu.flags.C);
  };
  // 0x31 : LD SP, nn
  instructions[0x31] = (): void => {
    cpu.sp = cb.memRead((cpu.pc + 1) & 0xffff) | (cb.memRead((cpu.pc + 2) & 0xffff) << 8);
    cpu.pc = (cpu.pc + 2) & 0xffff;
  };
  // 0x32 : LD (nn), A
  instructions[0x32] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (cpu.a << 8) | ((address + 1) & 0xff);
    cb.memWrite(address, cpu.a);
  };
  // 0x33 : INC SP
  instructions[0x33] = (): void => {
    cpu.sp = (cpu.sp + 1) & 0xffff;
  };
  // 0x34 : INC (HL)
  instructions[0x34] = (): void => {
    const address = cpu.l | (cpu.h << 8);
    cb.memWrite(address, doInc(cb.memRead(address)));
  };
  // 0x35 : DEC (HL)
  instructions[0x35] = (): void => {
    const address = cpu.l | (cpu.h << 8);
    cb.memWrite(address, doDec(cb.memRead(address)));
  };
  // 0x36 : LD (HL), n
  instructions[0x36] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    cb.memWrite(cpu.l | (cpu.h << 8), cb.memRead(cpu.pc));
  };
  // 0x37 : SCF
  instructions[0x37] = (): void => {
    cpu.flags.N = 0;
    cpu.flags.H = 0;
    cpu.flags.C = 1;
    updateXyFlags(cpu.a);
  };
  // 0x38 : JR C, n
  instructions[0x38] = (): void => {
    doConditionalRelativeJump(!!cpu.flags.C);
  };
  // 0x39 : ADD HL, SP
  instructions[0x39] = (): void => {
    doHlAdd(cpu.sp);
  };
  // 0x3a : LD A, (nn)
  instructions[0x3a] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    let address = cb.memRead(cpu.pc);
    cpu.pc = (cpu.pc + 1) & 0xffff;
    address |= cb.memRead(cpu.pc) << 8;
    cpu.wz = (address + 1) & 0xffff;

    cpu.a = cb.memRead(address);
  };
  // 0x3b : DEC SP
  instructions[0x3b] = (): void => {
    cpu.sp = (cpu.sp - 1) & 0xffff;
  };
  // 0x3c : INC A
  instructions[0x3c] = (): void => {
    cpu.a = doInc(cpu.a);
  };
  // 0x3d : DEC A
  instructions[0x3d] = (): void => {
    cpu.a = doDec(cpu.a);
  };
  // 0x3e : LD A, n
  instructions[0x3e] = (): void => {
    cpu.a = cb.memRead((cpu.pc + 1) & 0xffff);
    cpu.pc = (cpu.pc + 1) & 0xffff;
  };
  // 0x3f : CCF
  instructions[0x3f] = (): void => {
    cpu.flags.N = 0;
    cpu.flags.H = cpu.flags.C;
    cpu.flags.C = cpu.flags.C ? 0 : 1;
    updateXyFlags(cpu.a);
  };

  // 0xC0-0xFF: CONTROL FLOW / STACK / PREFIX / IMMEDIATE ALU

  // 0xc0 : RET NZ
  instructions[0xc0] = (): void => {
    doConditionalReturn(!cpu.flags.Z);
  };
  // 0xc1 : POP BC
  instructions[0xc1] = (): void => {
    const result = popWord();
    cpu.c = result & 0xff;
    cpu.b = (result & 0xff00) >>> 8;
  };
  // 0xc2 : JP NZ, nn
  instructions[0xc2] = (): void => {
    doConditionalAbsoluteJump(!cpu.flags.Z);
  };
  // 0xc3 : JP nn
  instructions[0xc3] = () => doConditionalAbsoluteJump(true);
  // 0xc4 : CALL NZ, nn
  instructions[0xc4] = (): void => {
    doConditionalCall(!cpu.flags.Z);
  };
  // 0xc5 : PUSH BC
  instructions[0xc5] = (): void => {
    pushWord(cpu, cb, cpu.c | (cpu.b << 8));
  };
  // 0xc6 : ADD A, n
  instructions[0xc6] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doAdd(cb.memRead(cpu.pc));
  };
  // 0xc7 : RST 00h
  instructions[0xc7] = (): void => {
    doReset(0x00);
  };
  // 0xc8 : RET Z
  instructions[0xc8] = (): void => {
    doConditionalReturn(!!cpu.flags.Z);
  };
  // 0xc9 : RET
  instructions[0xc9] = (): void => {
    cpu.wz = popWord();
    cpu.pc = (cpu.wz - 1) & 0xffff;
  };
  // 0xca : JP Z, nn
  instructions[0xca] = (): void => {
    doConditionalAbsoluteJump(!!cpu.flags.Z);
  };

  // CB prefix handler (bit operations)
  instructions[0xcb] = cbHandler;
  // 0xcc : CALL Z, nn
  instructions[0xcc] = (): void => {
    doConditionalCall(!!cpu.flags.Z);
  };
  // 0xcd : CALL nn
  instructions[0xcd] = () => doConditionalCall(true, 0);
  // 0xce : ADC A, n
  instructions[0xce] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doAdc(cb.memRead(cpu.pc));
  };
  // 0xcf : RST 08h
  instructions[0xcf] = (): void => {
    doReset(0x08);
  };
  // 0xd0 : RET NC
  instructions[0xd0] = (): void => {
    doConditionalReturn(!cpu.flags.C);
  };
  // 0xd1 : POP DE
  instructions[0xd1] = (): void => {
    const result = popWord();
    cpu.e = result & 0xff;
    cpu.d = (result & 0xff00) >>> 8;
  };
  // 0xd2 : JP NC, nn
  instructions[0xd2] = (): void => {
    doConditionalAbsoluteJump(!cpu.flags.C);
  };
  // 0xd3 : OUT (n), A
  instructions[0xd3] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    const port = cb.memRead(cpu.pc);
    cpu.wz = (cpu.a << 8) | ((port + 1) & 0xff);
    cb.ioWrite((cpu.a << 8) | port, cpu.a);
  };
  // 0xd4 : CALL NC, nn
  instructions[0xd4] = (): void => {
    doConditionalCall(!cpu.flags.C);
  };
  // 0xd5 : PUSH DE
  instructions[0xd5] = (): void => {
    pushWord(cpu, cb, cpu.e | (cpu.d << 8));
  };
  // 0xd6 : SUB n
  instructions[0xd6] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doSub(cb.memRead(cpu.pc));
  };
  // 0xd7 : RST 10h
  instructions[0xd7] = (): void => {
    doReset(0x10);
  };
  // 0xd8 : RET C
  instructions[0xd8] = (): void => {
    doConditionalReturn(!!cpu.flags.C);
  };
  // 0xd9 : EXX
  instructions[0xd9] = (): void => {
    let temp = cpu.b;
    cpu.b = cpu.bPrime;
    cpu.bPrime = temp;
    temp = cpu.c;
    cpu.c = cpu.cPrime;
    cpu.cPrime = temp;
    temp = cpu.d;
    cpu.d = cpu.dPrime;
    cpu.dPrime = temp;
    temp = cpu.e;
    cpu.e = cpu.ePrime;
    cpu.ePrime = temp;
    temp = cpu.h;
    cpu.h = cpu.hPrime;
    cpu.hPrime = temp;
    temp = cpu.l;
    cpu.l = cpu.lPrime;
    cpu.lPrime = temp;
  };
  // 0xda : JP C, nn
  instructions[0xda] = (): void => {
    doConditionalAbsoluteJump(!!cpu.flags.C);
  };
  // 0xdb : IN A, (n)
  instructions[0xdb] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    const port = (cpu.a << 8) | cb.memRead(cpu.pc);
    cpu.wz = (port + 1) & 0xffff;
    cpu.a = cb.ioRead(port);
  };
  // 0xdc : CALL C, nn
  instructions[0xdc] = (): void => {
    doConditionalCall(!!cpu.flags.C);
  };
  // 0xde : SBC n
  instructions[0xde] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doSbc(cb.memRead(cpu.pc));
  };
  // 0xdf : RST 18h
  instructions[0xdf] = (): void => {
    doReset(0x18);
  };
  // 0xe0 : RET PO
  instructions[0xe0] = (): void => {
    doConditionalReturn(!cpu.flags.P);
  };
  // 0xe1 : POP HL
  instructions[0xe1] = (): void => {
    const result = popWord();
    cpu.l = result & 0xff;
    cpu.h = (result & 0xff00) >>> 8;
  };
  // 0xe2 : JP PO, (nn)
  instructions[0xe2] = (): void => {
    doConditionalAbsoluteJump(!cpu.flags.P);
  };
  // 0xe3 : EX (SP), HL
  instructions[0xe3] = (): void => {
    let temp = cb.memRead(cpu.sp);
    cb.memWrite(cpu.sp, cpu.l);
    cpu.l = temp;
    temp = cb.memRead((cpu.sp + 1) & 0xffff);
    cb.memWrite((cpu.sp + 1) & 0xffff, cpu.h);
    cpu.h = temp;
    cpu.wz = (cpu.h << 8) | cpu.l;
  };
  // 0xe4 : CALL PO, nn
  instructions[0xe4] = (): void => {
    doConditionalCall(!cpu.flags.P);
  };
  // 0xe5 : PUSH HL
  instructions[0xe5] = (): void => {
    pushWord(cpu, cb, cpu.l | (cpu.h << 8));
  };
  // 0xe6 : AND n
  instructions[0xe6] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doAnd(cb.memRead(cpu.pc));
  };
  // 0xe7 : RST 20h
  instructions[0xe7] = (): void => {
    doReset(0x20);
  };
  // 0xe8 : RET PE
  instructions[0xe8] = (): void => {
    doConditionalReturn(!!cpu.flags.P);
  };
  // 0xe9 : JP (HL)
  instructions[0xe9] = (): void => {
    cpu.pc = cpu.l | (cpu.h << 8);
    cpu.pc = (cpu.pc - 1) & 0xffff;
  };
  // 0xea : JP PE, nn
  instructions[0xea] = (): void => {
    doConditionalAbsoluteJump(!!cpu.flags.P);
  };
  // 0xeb : EX DE, HL
  instructions[0xeb] = (): void => {
    let temp = cpu.d;
    cpu.d = cpu.h;
    cpu.h = temp;
    temp = cpu.e;
    cpu.e = cpu.l;
    cpu.l = temp;
  };
  // 0xec : CALL PE, nn
  instructions[0xec] = (): void => {
    doConditionalCall(!!cpu.flags.P);
  };
  // 0xed : ED Prefix
  instructions[0xed] = edHandler;
  // 0xee : XOR n
  instructions[0xee] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doXor(cb.memRead(cpu.pc));
  };
  // 0xef : RST 28h
  instructions[0xef] = (): void => {
    doReset(0x28);
  };
  // 0xf0 : RET P
  instructions[0xf0] = (): void => {
    doConditionalReturn(!cpu.flags.S);
  };
  // 0xf1 : POP AF
  instructions[0xf1] = (): void => {
    const result = popWord();
    setFlagsRegister(cpu, result & 0xff);
    cpu.a = (result & 0xff00) >>> 8;
  };
  // 0xf2 : JP P, nn
  instructions[0xf2] = (): void => {
    doConditionalAbsoluteJump(!cpu.flags.S);
  };
  // 0xf3 : DI
  instructions[0xf3] = (): void => {
    cpu.iff1 = cpu.iff2 = false;
  };
  // 0xf4 : CALL P, nn
  instructions[0xf4] = (): void => {
    doConditionalCall(!cpu.flags.S);
  };
  // 0xf5 : PUSH AF
  instructions[0xf5] = (): void => {
    pushWord(cpu, cb, getFlagsRegister() | (cpu.a << 8));
  };
  // 0xf6 : OR n
  instructions[0xf6] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doOr(cb.memRead(cpu.pc));
  };
  // 0xf7 : RST 30h
  instructions[0xf7] = (): void => {
    doReset(0x30);
  };
  // 0xf8 : RET M
  instructions[0xf8] = (): void => {
    doConditionalReturn(!!cpu.flags.S);
  };
  // 0xf9 : LD SP, HL
  instructions[0xf9] = (): void => {
    cpu.sp = cpu.l | (cpu.h << 8);
  };
  // 0xfa : JP M, nn
  instructions[0xfa] = (): void => {
    doConditionalAbsoluteJump(!!cpu.flags.S);
  };
  // 0xfb : EI
  instructions[0xfb] = (): void => {
    cpu.iff1 = cpu.iff2 = true;
    cpu.afterEi = true;
  };
  // 0xfc : CALL M, nn
  instructions[0xfc] = (): void => {
    doConditionalCall(!!cpu.flags.S);
  };
  // 0xfe : CP n
  instructions[0xfe] = (): void => {
    cpu.pc = (cpu.pc + 1) & 0xffff;
    doCp(cb.memRead(cpu.pc));
  };
  // 0xff : RST 38h
  instructions[0xff] = (): void => {
    doReset(0x38);
  };

  const registers = ['b', 'c', 'd', 'e', 'h', 'l', null, 'a'] as const;
  const alu = [doAdd, doAdc, doSub, doSbc, doAnd, doXor, doOr, doCp];
  return (opcode: number) => {
    if (opcode === 0x76) {
      cpu.halted = true;
    } else if (opcode >= 0x40 && opcode < 0xc0) {
      const src = registers[opcode & 7];
      const group = (opcode >> 3) & 7;
      const value = src ? cpu[src] : cb.memRead((cpu.h << 8) | cpu.l);
      if (opcode >= 0x80) {
        alu[group](value);
      } else {
        const dst = registers[group];
        if (dst) cpu[dst] = value;
        else cb.memWrite((cpu.h << 8) | cpu.l, value);
      }
    } else {
      instructions[opcode]();
    }
    cpu.cycleCounter += cycleCounts[opcode];
  };
};
