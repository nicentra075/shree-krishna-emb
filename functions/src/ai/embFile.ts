/**
 * Reads the facts and preview picture out of a Wilcom .EMB file.
 *
 * An EMB is an OLE compound document (the container old .doc files use). The
 * stitches themselves are in a closed format, but two parts are readable:
 *   - WilcomDesignInformationDDD: stitch count, colours, size, thread names
 *   - TRUEVIEW_ICON / DESIGN_ICON: a small preview picture, zlib compressed
 */
import { inflateSync } from "node:zlib";

const OLE_MAGIC = "d0cf11e0a1b11ae1";
/** Sector numbers from here up are markers (end of chain, free...). */
const MAX_SECTOR = 0xfffffffa;
/** A preview is a few KB; anything huge is a damaged or hostile file. */
const MAX_PREVIEW_BYTES = 20 * 1024 * 1024;

/** Property ids inside WilcomDesignInformationDDD. */
const Prop = {
  colors: 3,
  stitches: 6,
  height: 16,
  width: 17,
  units: 20,
  threads: 34,
} as const;
/** Used when a file doesn't carry its own scale. */
const DEFAULT_MM_PER_UNIT = 1 / 180;

/** Uncompressed 8-bit rows, top to bottom, 3 bytes (RGB) per pixel. */
export interface RawPicture {
  data: Buffer;
  width: number;
  height: number;
}

export interface EmbInfo {
  title: string | null;
  stitchCount: number;
  colorCount: number;
  heightMm: number;
  widthMm: number;
  threadColors: string[];
  /** An encoded JPEG, or raw pixels for the older small icon. */
  preview: { jpeg: Buffer } | { raw: RawPicture } | null;
}

/** The file isn't an EMB we can read. The message is safe to show. */
export class EmbError extends Error {}

function readStreams(file: Buffer): Map<string, Buffer> {
  if (file.length < 512 || file.toString("hex", 0, 8) !== OLE_MAGIC) {
    throw new EmbError("This is not a Wilcom EMB file.");
  }
  const sectorSize = 1 << file.readUInt16LE(30);
  const miniSize = 1 << file.readUInt16LE(32);
  const miniCutoff = file.readUInt32LE(56);
  const sector = (n: number) =>
    file.subarray((n + 1) * sectorSize, (n + 2) * sectorSize);

  const fat: number[] = [];
  const addFatSector = (n: number) => {
    const s = sector(n);
    for (let i = 0; i + 4 <= s.length; i += 4) fat.push(s.readUInt32LE(i));
  };
  for (let i = 76; i < 512; i += 4) {
    const n = file.readUInt32LE(i);
    if (n < MAX_SECTOR) addFatSector(n);
  }
  // Files over about 7 MB list their remaining FAT sectors in a DIFAT chain.
  let difat = file.readUInt32LE(68);
  for (let left = file.readUInt32LE(72); left > 0 && difat < MAX_SECTOR; left--) {
    const s = sector(difat);
    if (s.length < sectorSize) break;
    for (let i = 0; i < sectorSize - 4; i += 4) {
      const n = s.readUInt32LE(i);
      if (n < MAX_SECTOR) addFatSector(n);
    }
    difat = s.readUInt32LE(sectorSize - 4);
  }

  const follow = (
    first: number,
    table: number[],
    read: (n: number) => Buffer,
  ): Buffer => {
    const parts: Buffer[] = [];
    let n = first;
    while (n < MAX_SECTOR) {
      // A damaged file can point a chain back at itself.
      if (n >= table.length || parts.length > table.length) {
        throw new EmbError("This EMB file is damaged.");
      }
      parts.push(read(n));
      n = table[n];
    }
    return Buffer.concat(parts);
  };
  const chain = (first: number) => follow(first, fat, sector);

  const directory = chain(file.readUInt32LE(48));
  const miniFatBytes = chain(file.readUInt32LE(60));
  const miniFat: number[] = [];
  for (let i = 0; i + 4 <= miniFatBytes.length; i += 4) {
    miniFat.push(miniFatBytes.readUInt32LE(i));
  }

  let root: Buffer = Buffer.alloc(0);
  const streams = new Map<string, Buffer>();
  for (let at = 0; at + 128 <= directory.length; at += 128) {
    const nameLength = directory.readUInt16LE(at + 64);
    if (nameLength < 2 || nameLength > 64) continue;
    const name = directory.toString("utf16le", at, at + nameLength - 2);
    const type = directory[at + 66];
    const first = directory.readUInt32LE(at + 116);
    const size = directory.readUInt32LE(at + 120);
    if (type === 5) {
      root = chain(first); // always the first entry
    } else if (type === 2) {
      // The stitch data is large and unreadable, so don't collect it.
      if (name === "DesignDocument" || name === "Contents") continue;
      const bytes =
        size < miniCutoff
          ? follow(first, miniFat, (n) =>
              root.subarray(n * miniSize, (n + 1) * miniSize),
            )
          : chain(first);
      streams.set(name, bytes.subarray(0, size));
    }
  }
  return streams;
}

type PropValue = number | string | Buffer;

/** Reads the first section of an OLE property set as id -> value. */
function readProps(bytes: Buffer | undefined): Map<number, PropValue> {
  const props = new Map<number, PropValue>();
  if (!bytes || bytes.length < 48) return props;
  const section = bytes.readUInt32LE(44);
  const count = Math.min(bytes.readUInt32LE(section + 4), 500);
  for (let i = 0; i < count; i++) {
    const id = bytes.readUInt32LE(section + 8 + i * 8);
    const at = section + bytes.readUInt32LE(section + 12 + i * 8);
    if (id === 0 || at + 8 > bytes.length) continue; // 0 = dictionary of names
    const type = bytes.readUInt32LE(at);
    if (type === 2) props.set(id, bytes.readInt16LE(at + 4));
    else if (type === 3) props.set(id, bytes.readInt32LE(at + 4));
    else if (type === 5) props.set(id, bytes.readDoubleLE(at + 4));
    else if (type === 30 || type === 65) {
      const value = bytes.subarray(at + 8, at + 8 + bytes.readUInt32LE(at + 4));
      props.set(
        id,
        type === 65 ? value : value.toString("latin1").replace(/\0+$/, ""),
      );
    }
  }
  return props;
}

/** The older icon is an uncompressed 8-bit BMP, which sharp can't open. */
export function decodeBmp8(bmp: Buffer): RawPicture | null {
  if (bmp.length < 54 || bmp.toString("latin1", 0, 2) !== "BM") return null;
  const pixels = bmp.readUInt32LE(10);
  const headerSize = bmp.readUInt32LE(14);
  const width = bmp.readInt32LE(18);
  const signedHeight = bmp.readInt32LE(22);
  const height = Math.abs(signedHeight);
  const stride = (width + 3) & ~3;
  if (
    bmp.readUInt16LE(28) !== 8 ||
    bmp.readUInt32LE(30) !== 0 ||
    width < 1 ||
    height < 1 ||
    pixels + stride * height > bmp.length
  ) {
    return null;
  }
  const palette = 14 + headerSize;
  const data = Buffer.alloc(width * height * 3);
  for (let y = 0; y < height; y++) {
    // Rows are stored bottom to top unless the height is negative.
    const row = pixels + (signedHeight > 0 ? height - 1 - y : y) * stride;
    for (let x = 0; x < width; x++) {
      const color = palette + bmp[row + x] * 4;
      const to = (y * width + x) * 3;
      data[to] = bmp[color + 2];
      data[to + 1] = bmp[color + 1];
      data[to + 2] = bmp[color];
    }
  }
  return { data, width, height };
}

function readPreview(streams: Map<string, Buffer>): EmbInfo["preview"] {
  for (const name of ["TRUEVIEW_ICON", "DESIGN_ICON"]) {
    const packed = streams.get(name);
    if (!packed) continue;
    try {
      const bytes = inflateSync(packed.subarray(4), {
        maxOutputLength: MAX_PREVIEW_BYTES,
      });
      if (bytes.readUInt16BE(0) === 0xffd8) return { jpeg: bytes };
      const raw = decodeBmp8(bytes);
      if (raw) return { raw };
    } catch {
      // A bad picture shouldn't hide the facts; try the next one.
    }
  }
  return null;
}

export function readEmb(file: Buffer): EmbInfo {
  try {
    const streams = readStreams(file);
    const props = readProps(streams.get("\x05WilcomDesignInformationDDD"));
    const summary = readProps(streams.get("\x05SummaryInformation"));
    const number = (id: number) => {
      const v = props.get(id);
      return typeof v === "number" && v > 0 ? v : 0;
    };
    if (number(Prop.stitches) === 0) {
      throw new EmbError("This EMB file has no design details inside it.");
    }

    const units = props.get(Prop.units);
    const scale =
      units instanceof Buffer && units.length >= 8 ? units.readDoubleLE(0) : 0;
    const mmPerUnit = scale > 0 && scale < 1 ? scale : DEFAULT_MM_PER_UNIT;

    const threads = props.get(Prop.threads);
    const threadColors =
      typeof threads === "string"
        ? threads
            .split("\n")
            .map((line) => (line.split("\t")[6] ?? "").trim())
            .filter((name) => name.length > 0)
        : [];
    const title = summary.get(2);
    return {
      title: typeof title === "string" && title.trim() ? title.trim() : null,
      stitchCount: number(Prop.stitches),
      colorCount: number(Prop.colors),
      heightMm: Math.round(number(Prop.height) * mmPerUnit),
      widthMm: Math.round(number(Prop.width) * mmPerUnit),
      threadColors: [...new Set(threadColors)],
      preview: readPreview(streams),
    };
  } catch (e) {
    if (e instanceof EmbError) throw e;
    // Reading past the end: the file is cut short or not what it claims.
    throw new EmbError("This EMB file is damaged.");
  }
}
