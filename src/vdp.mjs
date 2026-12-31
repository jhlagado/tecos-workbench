// Render the VDP's video from memory
// and registers. Text at 80/40 columns
// uses six-pixel cells. Graphics I uses
// 32 columns with eight-pixel cells.

const PALETTE = [
  0x000000, 0x000000, 0x21c842, 0x5edc78, 0x5455ed, 0x7d76fc, 0xd4524d, 0x42ebf5,
  0xfc5554, 0xff7978, 0xd4c154, 0xe6ce80, 0x21b03b, 0xc95bba, 0xcccccc, 0xffffff,
];

function put(d, x, y, rgb) {
  const o = (y * 256 + x) * 4;
  d[o] = (rgb >> 16) & 0xff;
  d[o + 1] = (rgb >> 8) & 0xff;
  d[o + 2] = rgb & 0xff;
  d[o + 3] = 255;
}

/**
 * Draw sprites over the background.
 * Read up to 32 attribute entries or
 * stop at Y=D0h. Register 1 bit 1 selects
 * 8x8 or 16x16 pixels. Bit 0 doubles
 * both dimensions. Sprite 0 is in front.
 * Early clock moves a sprite 32 pixels
 * left. No four-per-line limit or
 * collision flag is modelled.
 */
function drawSprites(d, r, vram) {
  const attrs = (r[5] & 0x7f) * 0x80;
  const pats = (r[6] & 0x07) * 0x800;
  const size = r[1] & 0x02 ? 16 : 8;
  const mag = r[1] & 0x01 ? 2 : 1;
  let count = 0;
  while (count < 32 && vram[attrs + count * 4] !== 0xd0) count += 1;
  for (let i = count - 1; i >= 0; i -= 1) {
    const a = attrs + i * 4;
    let y = (vram[a] + 1) & 0xff;
    if (y > 0xe0) y -= 256;
    const colourByte = vram[a + 3];
    const x = vram[a + 1] - (colourByte & 0x80 ? 32 : 0);
    const colour = colourByte & 0x0f;
    if (colour === 0) continue;
    const name = size === 16 ? vram[a + 2] & 0xfc : vram[a + 2];
    for (let py = 0; py < size; py += 1) {
      for (let px = 0; px < size; px += 1) {
        const byte = vram[pats + name * 8 + (px >> 3) * 16 + py];
        if (!(byte & (0x80 >> (px & 7)))) continue;
        for (let my = 0; my < mag; my += 1) for (let mx = 0; mx < mag; mx += 1) {
          const sx = x + px * mag + mx, sy = y + py * mag + my;
          if (sx >= 0 && sx < 256 && sy >= 0 && sy < 192) put(d, sx, sy, PALETTE[colour]);
        }
      }
    }
  }
}

/** Test for 80-column text mode. */
export function isText80(registers) {
  return (registers[0] & 0x04) !== 0 && (registers[1] & 0x10) !== 0;
}

/**
 * Render 80-column text to 512x192 pixels.
 * Use six-pixel cells between 16-pixel
 * borders. Names start at a 4 KiB
 * boundary. Register 7 sets colours.
 */
export function renderText80(image, snapshot) {
  const d = image.data;
  const r = snapshot.registers;
  const vram = snapshot.vram;
  const backdrop = PALETTE[r[7] & 0x0f];
  const fg = PALETTE[r[7] >> 4];
  const names = (r[2] & 0x0c) << 10;
  const patterns = (r[4] & 0x07) * 0x800;
  const put80 = (x, y, rgb) => {
    const o = (y * 512 + x) * 4;
    d[o] = (rgb >> 16) & 0xff;
    d[o + 1] = (rgb >> 8) & 0xff;
    d[o + 2] = rgb & 0xff;
    d[o + 3] = 255;
  };
  for (let y = 0; y < 192; y += 1) {
    for (let x = 0; x < 16; x += 1) {
      put80(x, y, backdrop);
      put80(496 + x, y, backdrop);
    }
  }
  const on = (r[1] & 0x40) !== 0;
  for (let row = 0; row < 24; row += 1) {
    for (let col = 0; col < 80; col += 1) {
      const code = vram[names + row * 80 + col];
      for (let line = 0; line < 8; line += 1) {
        const bits = on ? vram[patterns + code * 8 + line] : 0;
        for (let px = 0; px < 6; px += 1) put80(16 + col * 6 + px, row * 8 + line, bits & (0x80 >> px) ? fg : backdrop);
      }
    }
  }
}

/**
 * Render the current mode to 256x192.
 * A disabled display is filled with its
 * backdrop colour and returns true.
 */
export function renderVdp(image, snapshot) {
  const d = image.data;
  const r = snapshot.registers;
  const vram = snapshot.vram;
  const backdrop = PALETTE[r[7] & 0x0f];
  const enabled = (r[1] & 0x40) !== 0;
  const text = (r[1] & 0x10) !== 0;
  const graphics2 = (r[0] & 2) !== 0;
  const multicolour = (r[1] & 8) !== 0;
  if (!enabled) {
    for (let y = 0; y < 192; y += 1) for (let x = 0; x < 256; x += 1) put(d, x, y, backdrop);
    return true;
  }
  if (text) {
    const names = (r[2] & 0x0f) * 0x400;
    const patterns = (r[4] & 0x07) * 0x800;
    const fg = PALETTE[r[7] >> 4];
    for (let y = 0; y < 192; y += 1) {
      for (let x = 0; x < 8; x += 1) {
        put(d, x, y, backdrop);
        put(d, 248 + x, y, backdrop);
      }
    }
    for (let row = 0; row < 24; row += 1) {
      for (let col = 0; col < 40; col += 1) {
        const code = vram[names + row * 40 + col];
        for (let line = 0; line < 8; line += 1) {
          const bits = vram[patterns + code * 8 + line];
          for (let px = 0; px < 6; px += 1) put(d, 8 + col * 6 + px, row * 8 + line, bits & (0x80 >> px) ? fg : backdrop);
        }
      }
    }
    return true;
  }
  {
    const names = (r[2] & 0x0f) * 0x400;
    const patterns = (r[4] & 0x07) * 0x800;
    const colors = r[3] * 0x40;
    for (let row = 0; row < 24; row += 1) {
      for (let col = 0; col < 32; col += 1) {
        const code = vram[names + row * 32 + col];
        for (let line = 0; line < 8; line += 1) {
          // Graphics II splits the screen into thirds. R3 and R4 mask
          // the offsets independently, allowing shared table sections.
          const offset = ((row >> 3) << 11) | (code << 3) | line;
          const pattern = graphics2
            ? (patterns & 0x2000) | (offset & ((patterns & 0x1800) | 0x7ff))
            : patterns + code * 8 + line;
          const colour = graphics2
            ? (colors & 0x2000) | (offset & ((colors & 0x1fc0) | 63))
            : colors + (code >> 3);
          const c = multicolour ? vram[patterns + code * 8 + (row % 4) * 2 + (line >> 2)] : vram[colour];
          const bits = multicolour ? 0xf0 : vram[pattern];
          const fg = (c >> 4) === 0 ? backdrop : PALETTE[c >> 4];
          const bg = (c & 15) === 0 ? backdrop : PALETTE[c & 15];
          for (let px = 0; px < 8; px += 1) put(d, col * 8 + px, row * 8 + line, bits & (0x80 >> px) ? fg : bg);
        }
      }
    }
    drawSprites(d, r, vram);
    return true;
  }
}
