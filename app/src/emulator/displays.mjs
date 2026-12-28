// Each attached panel owns its canvases, scan history and dot levels.
import { serializeTec1gUpdateFromRuntimeState } from "@jhlagado/debug80-runtime/platforms/tec1g/update-controller";
import { isText80, renderText80, renderVdp } from "@core/vdp.mjs";
import { createLcdRenderer } from "@core/lcd.mjs";

export function createView(el) {
  return {
    ledScan: { id: -1, at: 0, rows: null },
    el,
    off: [],
    vdpCtx: el.vdp.getContext("2d"),
    glcdCtx: el.glcd.getContext("2d"),
    glcd: { target: new Uint8Array(8192), level: new Float32Array(8192), at: null, settled: false, step: 0 },
    vdpBitmap: offscreen(256, 192),
    wide: offscreen(512, 192),
    glcdBitmap: offscreen(128, 64),
    lcd: createLcdRenderer(el.lcd),
    digits: buildDigits(el.digits),
    leds: buildLeds(el.leds),
  };
}

/** An off-screen W by H canvas, its context and an image to draw into it. */
function offscreen(w, h) {
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext("2d");
  return [canvas, ctx, ctx.createImageData(w, h)];
}

// Port 02h segment bits: 0 a, 1 f, 2 g, 3 b, 4 dp, 5 c, 6 e and 7 d.
const SEGMENTS = [
  ["a", 0, "M8 4h20l-3 4H11z"],
  ["f", 1, "M6 6l4 4v14l-4 3z"],
  ["g", 2, "M9 28h18l2 2-2 2H9l-2-2z"],
  ["b", 3, "M30 6v21l-4-3V10z"],
  ["dp", 4, "M32 50a2.5 2.5 0 1 0 0.1 0z"],
  ["c", 5, "M30 33v21l-4-4V36z"],
  ["e", 6, "M6 33l4 3v14l-4 4z"],
  ["d", 7, "M11 52h14l3 4H8z"],
];

function buildDigits(host) {
  host.replaceChildren();
  const digits = [];
  for (let i = 0; i < 6; i += 1) {
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("viewBox", "0 0 36 60");
    for (const [, bit, d] of SEGMENTS) {
      const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
      path.setAttribute("d", d);
      path.setAttribute("class", "seg");
      path.dataset.bit = String(bit);
      svg.appendChild(path);
    }
    host.appendChild(svg);
    digits.push([...svg.querySelectorAll("path")]);
  }
  return digits;
}

function buildLeds(host) {
  host.replaceChildren();
  const leds = [];
  for (let i = 0; i < 64; i += 1) leds.push(host.appendChild(document.createElement("div")));
  return leds;
}

export function drawPanel(view, m, now) {
  const p = serializeTec1gUpdateFromRuntimeState(m.tec1g.state);
  drawVdp(view, p.tms9918, m.tec1g.state.display.tms9918);
  setGlcd(view, p.glcd, p.glcdState);
  drawDigits(view, p.digits);
  drawLeds(view, p);
  view.lcd.update(p, now);
  const latch = `latch ${hex2(m.sysCtrl)}  window ${m.physicalBank < 0 ? "classic" : `bank ${m.physicalBank}`}  caps ${p.capsLock ? "on" : "off"}`;
  if (view.el.latch.textContent !== latch) view.el.latch.textContent = latch;
}

const hex2 = (v) => v.toString(16).toUpperCase().padStart(2, "0") + "h";

function drawVdp(view, vdp, device) {
  const { vdpCtx, el } = view;
  if (!vdp?.active) {
    vdpCtx.fillStyle = "#000";
    vdpCtx.fillRect(0, 0, el.vdp.width, el.vdp.height);
    return;
  }
  const snapshot = device.stateSnapshot();
  const r = snapshot.registers;
  vdpCtx.imageSmoothingEnabled = false;
  if (isText80(r)) {
    const [bitmap, ctx, image] = view.wide;
    renderText80(image, snapshot);
    ctx.putImageData(image, 0, 0);
    vdpCtx.drawImage(bitmap, 0, 0, el.vdp.width, el.vdp.height);
    return;
  }
  const [bitmap, ctx, image] = view.vdpBitmap;
  const ownMode = (r[1] & 0x10) !== 0 || ((r[1] & 0x18) === 0 && (r[0] & 0x02) === 0);
  renderVdp(image, snapshot, ownMode ? null : vdp.framebuffer);
  ctx.putImageData(image, 0, 0);
  vdpCtx.drawImage(bitmap, 0, 0, el.vdp.width, el.vdp.height);
}

function drawDigits(view, digits) {
  for (let i = 0; i < 6; i += 1) {
    const value = digits?.[5 - i] ?? 0; // Index 5 is leftmost.
    for (const path of view.digits[i]) path.classList.toggle("on", (value & (1 << Number(path.dataset.bit))) !== 0);
  }
}

// Display the last complete matrix scan while scanning continues. After 100
// ms without a new scan, display the current latched rows instead.
function drawLeds(view, p) {
  const last = p.matrixScanCycles?.at(-1);
  if (last && last.id !== view.ledScan.id) view.ledScan = { id: last.id, at: performance.now(), rows: last.rows };
  const { ledScan } = view;
  const scanning = ledScan.rows && performance.now() - ledScan.at < 100;
  const plane = (name, row) => {
    if (!scanning) return p[name]?.[row] ?? 0;
    const image = ledScan.rows.find((r) => r.row === row);
    return image ? image[{ matrix: "red", matrixGreen: "green", matrixBlue: "blue" }[name]] : 0;
  };
  for (let row = 0; row < 8; row += 1) {
    for (let col = 0; col < 8; col += 1) {
      const bit = 0x80 >> col;
      const r = plane("matrix", row) & bit ? 255 : 0;
      const g = plane("matrixGreen", row) & bit ? 220 : 0;
      const b = plane("matrixBlue", row) & bit ? 255 : 0;
      view.leds[row * 8 + col].style.background = r || g || b ? `rgb(${r},${g},${b})` : "";
    }
  }
}

// The GLCD's look: a pale blue-grey backlight, which shows between the dots,
// and a lit and an unlit dot. The board's is yellow-green; this one is the
// emulator's own.
const GLCD_LOOK = { back: "#bccce8", lit: [30, 38, 86], unlit: [178, 194, 226] };

// An LCD answers slowly: a dot darkens quickly and fades a little more
// slowly, so a change shows for a moment as a ghost. Each dot's shade eases
// toward what the machine set, with these time constants: the panel's feel,
// kept short so it doesn't get in the way of reading.
const GLCD_RISE_MS = 8;
const GLCD_FALL_MS = 22;

/** Take the dots the machine has set as the GLCD's targets; glcdTick shows them. */
function setGlcd(view, bytes, glcdState) {
  const g = view.glcd;
  const on = glcdState?.displayOn && glcdState?.graphicsOn && bytes;
  for (let row = 0, i = 0; row < 64; row += 1) {
    for (let col = 0; col < 128; col += 1, i += 1) {
      const lit = on && (bytes[row * 16 + (col >> 3)] & (0x80 >> (col & 7))) !== 0 ? 1 : 0;
      if (g.target[i] !== lit) {
        g.target[i] = lit;
        g.settled = false;
      }
    }
  }
}

/**
 * Move each dot's shade toward its target for the time since the last tick,
 * and draw the GLCD's 128 by 64 dots, each a square with the backlight between
 * them. Nothing is drawn once every dot has settled.
 */
export function glcdTick(view, now) {
  const g = view.glcd;
  const step = fitGlcd(view, view.el.glcd);
  if (g.settled && g.step === step) return;
  const dt = g.at === null ? Infinity : Math.max(0, now - g.at);
  g.at = now;
  g.step = step;
  const rise = 1 - Math.exp(-dt / GLCD_RISE_MS);
  const fall = 1 - Math.exp(-dt / GLCD_FALL_MS);
  const [bitmap, ctx, image] = view.glcdBitmap;
  const { lit, unlit } = GLCD_LOOK;
  const d = image.data;
  let settled = true;
  for (let i = 0, o = 0; i < 8192; i += 1, o += 4) {
    const target = g.target[i];
    let level = g.level[i];
    if (level !== target) {
      level += (target - level) * (target > level ? rise : fall);
      if (Math.abs(target - level) < 0.02) level = target;
      else settled = false;
      g.level[i] = level;
    }
    d[o] = unlit[0] + (lit[0] - unlit[0]) * level;
    d[o + 1] = unlit[1] + (lit[1] - unlit[1]) * level;
    d[o + 2] = unlit[2] + (lit[2] - unlit[2]) * level;
    d[o + 3] = 255;
  }
  g.settled = settled;
  ctx.putImageData(image, 0, 0);
  const { glcdCtx: out, el } = view;
  const edge = GLCD_EDGE * step;
  const width = 128 * step;
  const height = 64 * step;
  out.imageSmoothingEnabled = false;
  out.fillStyle = GLCD_LOOK.back;
  out.fillRect(0, 0, el.glcd.width, el.glcd.height);
  out.drawImage(bitmap, edge, edge, width, height);
  // The backlight between the dots: about a seventh of each dot's pitch.
  const gap = step >= 4 ? Math.max(1, Math.round(step / 7)) : 0;
  if (!gap) return;
  for (let x = edge + step - gap; x < edge + width; x += step) out.fillRect(x, edge, gap, height);
  for (let y = edge + step - gap; y < edge + height; y += step) out.fillRect(edge, y, width, gap);
}

/** The glass around the dots, in dots, as on the module. */
const GLCD_EDGE = 3;

/**
 * Give the GLCD's canvas a whole number of device pixels for each dot, as many
 * as its frame has room for, so every dot and gap is the same size. Returns the
 * dot pitch in canvas pixels.
 */
function fitGlcd(view, canvas) {
  const frame = canvas.parentElement;
  const ratio = devicePixelRatio || 1;
  const key = `${frame.clientWidth}@${ratio}`;
  if (view.glcdFit?.key === key) return view.glcdFit.step;
  const style = getComputedStyle(frame);
  const room = frame.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
  const dots = 128 + 2 * GLCD_EDGE;
  const step = Math.max(1, Math.floor((room * ratio) / dots));
  view.glcdFit = { key, step };
  if (canvas.width !== step * dots) {
    canvas.width = step * dots;
    canvas.height = step * (64 + 2 * GLCD_EDGE);
    canvas.style.width = `${(step * dots) / ratio}px`;
  }
  return step;
}
