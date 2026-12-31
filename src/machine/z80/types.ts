export interface Bus {
  memRead: (addr: number) => number;
  memWrite: (addr: number, value: number) => void;
  ioRead: (port: number) => number;
  ioWrite: (port: number, value: number) => void;
}

export interface Cpu {
  b: number;
  a: number;
  c: number;
  d: number;
  e: number;
  h: number;
  l: number;
  aPrime: number;
  bPrime: number;
  cPrime: number;
  dPrime: number;
  ePrime: number;
  hPrime: number;
  lPrime: number;
  ix: number;
  iy: number;
  i: number;
  r: number;
  sp: number;
  pc: number;
  wz: number;
  flags: Flags;
  flagsPrime: Flags;
  imode: number;
  iff1: boolean;
  iff2: boolean;
  halted: boolean;
  afterEi: boolean;
  cycleCounter: number;
}

export type Flags = {
  S: number;
  Z: number;
  Y: number;
  H: number;
  X: number;
  P: number;
  N: number;
  C: number;
};
