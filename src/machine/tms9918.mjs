// TEC-1G ports BEh (data) and BFh (control/status).
// The video clock signals vertical blank independently of browser repaint.
export class Tms9918 {
  registers = new Uint8Array(8);
  vram = new Uint8Array(0x4000);
  #first = null;
  #address = 0;
  #buffer = 0;
  #status = 0;

  // /INT is level sensitive. Neither DI nor CPU acknowledgement clears F.
  get intAsserted() {
    return !!((this.#status & 0x80) && (this.registers[1] & 0x20));
  }

  verticalBlank() {
    this.#status |= 0x80;
  }

  readStatus() {
    this.#first = null;
    const status = this.#status;
    this.#status &= 0x1f;
    return status;
  }

  writeControl(byte) {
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
    this.#first = null;
    const value = this.#buffer;
    this.#prefetch();
    return value;
  }

  writeData(byte) {
    this.#first = null;
    this.vram[this.#address] = this.#buffer = byte;
    this.#address = (this.#address + 1) & 0x3fff;
  }
}
