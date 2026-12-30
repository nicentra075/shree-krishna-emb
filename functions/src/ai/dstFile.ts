/**
 * Draws a picture of a Tajima .DST file from its stitches.
 *
 * After a 512 byte header, every stitch is 3 bytes: needle movement in 0.1 mm
 * steps, plus flags for jumps and colour changes. DST stores no colours, so
 * each thread gets a different one here.
 */
import type { RawPicture } from "./embFile";

const HEADER_BYTES = 512;
const SIZE = 1000;
const MARGIN = 20;
const THREADS = [
  [31, 78, 160],
  [176, 38, 50],
  [22, 122, 62],
  [196, 120, 12],
  [112, 48, 150],
  [10, 128, 138],
];

interface Line {
  x1: number;
  y1: number;
  x2: number;
  y2: number;
  thread: number;
}

/** Each entry: byte index, bit, movement. */
const DX: Array<[number, number, number]> = [
  [0, 0, 1], [0, 1, -1], [0, 2, 9], [0, 3, -9],
  [1, 0, 3], [1, 1, -3], [1, 2, 27], [1, 3, -27],
  [2, 2, 81], [2, 3, -81],
];
const DY: Array<[number, number, number]> = [
  [0, 7, 1], [0, 6, -1], [0, 5, 9], [0, 4, -9],
  [1, 7, 3], [1, 6, -3], [1, 5, 27], [1, 4, -27],
  [2, 5, 81], [2, 4, -81],
];

function readLines(file: Buffer): Line[] {
  const move = (at: number, table: typeof DX) =>
    table.reduce((sum, [b, bit, by]) => (file[at + b] >> bit) & 1 ? sum + by : sum, 0);
  const lines: Line[] = [];
  let x = 0;
  let y = 0;
  let thread = 0;
  for (let at = HEADER_BYTES; at + 3 <= file.length; at += 3) {
    const flags = file[at + 2];
    if ((flags & 0xf3) === 0xf3) break; // end of design
    const nextX = x + move(at, DX);
    const nextY = y + move(at, DY);
    if ((flags & 0xc3) === 0xc3) thread++;
    else if ((flags & 0x80) === 0) {
      lines.push({ x1: x, y1: y, x2: nextX, y2: nextY, thread });
    }
    x = nextX;
    y = nextY;
  }
  return lines;
}

/** The stitches on white, or null when the file isn't a readable DST. */
export function drawDst(file: Buffer): RawPicture | null {
  // Every DST header starts with the design's label.
  if (file.toString("latin1", 0, 3) !== "LA:") return null;
  const lines = readLines(file);
  if (lines.length === 0) return null;

  let [left, right, bottom, top] = [Infinity, -Infinity, Infinity, -Infinity];
  for (const l of lines) {
    left = Math.min(left, l.x1, l.x2);
    right = Math.max(right, l.x1, l.x2);
    bottom = Math.min(bottom, l.y1, l.y2);
    top = Math.max(top, l.y1, l.y2);
  }
  const scale = (SIZE - 2 * MARGIN) / Math.max(right - left, top - bottom, 1);
  const width = Math.round((right - left) * scale) + 2 * MARGIN;
  const height = Math.round((top - bottom) * scale) + 2 * MARGIN;
  const data = Buffer.alloc(width * height * 3, 255);

  for (const l of lines) {
    const x1 = (l.x1 - left) * scale + MARGIN;
    const y1 = (top - l.y1) * scale + MARGIN; // DST counts upwards
    const dx = (l.x2 - l.x1) * scale;
    const dy = (l.y1 - l.y2) * scale;
    const steps = Math.max(1, Math.ceil(Math.max(Math.abs(dx), Math.abs(dy))));
    const color = THREADS[l.thread % THREADS.length];
    for (let i = 0; i <= steps; i++) {
      const px = Math.min(width - 1, Math.round(x1 + (dx * i) / steps));
      const py = Math.min(height - 1, Math.round(y1 + (dy * i) / steps));
      data.set(color, (py * width + px) * 3);
    }
  }
  return { data, width, height };
}
