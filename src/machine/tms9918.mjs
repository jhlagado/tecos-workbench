// TEC-1G ports BEh (data) and BFh (control/status).
// The video clock signals vertical blank independently of browser repaint.
export class Tms9918 {
  active = true;
  #elapsed = 0;

  // The Workbench board has a PAL display at 50 Hz and a 4 MHz CPU.
  advanceCycles(cycles) {
    if (!this.active) return;
    this.#elapsed += cycles;
    if (this.#elapsed >= 80000) {
      this.#elapsed %= 80000;
      this.verticalBlank();
    }
  }

  setActive(active) {
    this.active = active;
  }
  reset() {
    this.#elapsed = this.#status = this.#address = this.#buffer = 0;
    this.#first = null;
    this.registers.fill(0);
    this.vram.fill(0);
  }

  registers = new Uint8Array(8);
  vram = new Uint8Array(0x4000);
  #first = null;
  #address = 0;
  #buffer = 0;
  #status = 0;

  // /INT is level sensitive. Neither DI nor CPU acknowledgement clears F.
  get intAsserted() {
    return this.active && !!(this.#status & 0x80 && this.registers[1] & 0x20);
  }

  verticalBlank() {
    this.#status |= 0x80;
  }

  readStatus() {
    if (!this.active) return 0xff;
    this.#first = null;
    const status = this.#status;
    this.#status &= 0x1f;
    return status;
  }

  writeControl(byte) {
    if (!this.active) return;
    const first = this.#first;
    if (first === null) {
      this.#first = byte;
      return;
    }
    this.#first = null;
    if (byte & 0x80) {
      this.registers[byte & 7] = first;
      return;
    }
    this.#address = ((byte & 0x3f) << 8) | first;
    if (!(byte & 0x40)) this.#prefetch();
  }

  #prefetch() {
    this.#buffer = this.vram[this.#address];
    this.#address = (this.#address + 1) & 0x3fff;
  }

  readData() {
    if (!this.active) return 0xff;
    this.#first = null;
    const value = this.#buffer;
    this.#prefetch();
    return value;
  }

  writeData(byte) {
    if (!this.active) return;
    this.#first = null;
    this.vram[this.#address] = this.#buffer = byte;
    this.#address = (this.#address + 1) & 0x3fff;
  }
}
