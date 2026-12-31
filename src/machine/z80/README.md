# Workbench Z80

The CPU takes a bus with four synchronous operations. Each address and
port is 16 bits. Reads return a byte and writes take a byte.

```ts
const cpu = new Z80(bus);
const clocks = cpu.step(vdp.intAsserted);
```

Advance the board clock by the returned T states before sampling the
interrupt line again. An accepted interrupt takes a separate step. In IM 0
and IM 2 the optional second argument supplies the data bus byte during
acknowledgement. Its default is FFh. HALT keeps the clock running in
four-state steps. The board owns the interrupt sources and acknowledgements.

The core runs at instruction granularity. It models maskable interrupts.
It has no NMI input, wait states or bus-cycle timing. The rare NMOS P/V
behaviour when an interrupt coincides with LD A,I or LD A,R is unmodelled.

The instruction implementations derive from the js8080 port in
[jhlagado/debug80-runtime](https://github.com/jhlagado/debug80-runtime/tree/f5ca45d756ff500a8629d102feb5860dfff1eb61/src/z80)
under GPL-3.0-or-later. The module runs without that package.
