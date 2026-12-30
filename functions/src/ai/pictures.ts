/** Reads stored files and turns pictures into the size we send and show. */
import { getStorage } from "firebase-admin/storage";
import { logger } from "firebase-functions/v2";
import { HttpsError } from "firebase-functions/v2/https";
import sharp from "sharp";

import { MAX_INPUT_PX } from "./cloudflare";
import type { EmbInfo, RawPicture } from "./embFile";

/** Matches the 25 MB upload limit in storage.rules. */
const MAX_FILE_BYTES = 25 * 1024 * 1024;
/** Below this the embedded preview is only a rough shape. */
const CLEAR_PREVIEW_PX = 200;

export async function readStored(path: string): Promise<Buffer> {
  const file = getStorage().bucket().file(path);
  const [exists] = await file.exists();
  if (!exists) {
    throw new HttpsError("not-found", "That file is no longer in the library.");
  }
  const [meta] = await file.getMetadata();
  if (Number(meta.size ?? 0) > MAX_FILE_BYTES) {
    throw new HttpsError("invalid-argument", "That file is larger than 25 MB.");
  }
  const [bytes] = await file.download();
  return bytes;
}

/** A small JPEG on white, the shape the AI service accepts. */
export async function toReference(picture: sharp.Sharp): Promise<Buffer> {
  try {
    return await picture
      .rotate() // honour the phone's orientation flag
      .resize(MAX_INPUT_PX, MAX_INPUT_PX, {
        fit: "inside",
        withoutEnlargement: true,
      })
      .flatten({ background: "#ffffff" })
      .jpeg({ quality: 95 })
      .toBuffer();
  } catch (e) {
    logger.warn("AI: picture could not be opened", e);
    throw new HttpsError(
      "invalid-argument",
      "That picture could not be opened. Use a JPG, PNG or WebP photo.",
    );
  }
}

export const fromRaw = ({ data, width, height }: RawPicture): sharp.Sharp =>
  sharp(data, { raw: { width, height, channels: 3 } });

export async function previewOf(
  info: EmbInfo,
): Promise<{ jpeg: Buffer; isClear: boolean } | null> {
  if (!info.preview) return null;
  const picture =
    "jpeg" in info.preview
      ? sharp(info.preview.jpeg)
      : fromRaw(info.preview.raw);
  try {
    const { width = 0 } = await picture.metadata();
    return {
      jpeg: await toReference(picture),
      isClear: width >= CLEAR_PREVIEW_PX,
    };
  } catch {
    return null; // the facts are still useful without a picture
  }
}
