# The Workbench TEC-1G

The browser and the board tests run the same machine. The [Z80](z80/README.md)
executes one instruction, interrupt acknowledgement or HALT cycle at a time.
The board advances its peripherals by the elapsed T states. Browser repaint
timing has no effect on the interrupt line.

The machine maps the 16 KB ROM at C000h and overlays its first 2 KB at
reset. The system latch controls the overlay, RAM protection and expansion
banks. SD and clock traffic passes through the guest's port instructions.
The card library supplies the image and retains responsibility for saving
versions. The matrix keyboard, serial port, LCD, GLCD and video display
belong to the board.

## Video interrupts

The 4 MHz model uses a 50 Hz frame clock. Each 80,000 T states the VDP
sets its frame flag. With bit 5 of register 1 set, the flag asserts INT
until the program reads port BFh or disables interrupts at the VDP.
The CPU samples INT between instructions, including during HALT. DI masks
the request without clearing the flag. The board has no NMI connection
to the VDP. Address 0066h remains available to the CP/M file control block.

The display renderer reads the registers and 16 KB of VRAM directly.
The model does not simulate scanline timing, sprite collision or fifth
sprite status. Frame timing is a simulation assumption. It has not been
measured on a physical board.

## Sources and checks

The peripheral implementations were adapted from
[Debug80 runtime f5ca45d](https://github.com/jhlagado/debug80-runtime/tree/f5ca45d/src/platforms)
and the board integration from [Tecos 600ea049](https://github.com/jhlagado/tecos/blob/600ea049/host/machine.mjs)
under GPL-3.0-or-later. Workbench uses local modules for the CPU, bus and
devices. The pinned Tecos checkout still supplies firmware, symbols, media
and the tools for building those inputs.

After preparing the firmware and building Workbench, run the board checks
from the repository root.

```sh
APP_BUILT=1 node --test --test-concurrency=1 test/boards.test.mjs test/machine.test.mjs test/vdp-graphics.test.mjs test/z80-interrupt.test.mjs
```
