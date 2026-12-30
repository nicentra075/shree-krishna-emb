/**
 * getDesignFilePreviews: onCall, staff only. No AI is used.
 *
 * Input:  { paths: string[] }  Storage paths under design_files/ (up to 50)
 * Output: { previews: { [path]: base64 JPEG | null } }
 *
 * Lets staff see a design before choosing its file. EMB files carry a small
 * picture; DST files are drawn from their stitches. Other formats are closed,
 * so they return null. Uploaded files never change, so results are cached.
 */
import { createHash } from "node:crypto";
import { logger } from "firebase-functions/v2";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { Collections } from "../config/constants";
import { isDesignFilePath } from "../downloads/designFiles";
import { assertStaff } from "../lib/auth";
import { db } from "../lib/firebase";
import { drawDst } from "./dstFile";
import { EmbError, readEmb } from "./embFile";
import { fromRaw, previewOf, readStored, toReference } from "./pictures";

const MAX_PATHS = 50;
/** Files can be 25 MB each, so only a few are held in memory together. */
const AT_ONCE = 4;

async function makePreview(path: string): Promise<Buffer | null> {
  const file = await readStored(path);
  if (path.toLowerCase().endsWith(".dst")) {
    const drawn = drawDst(file);
    return drawn && toReference(fromRaw(drawn));
  }
  try {
    return (await previewOf(readEmb(file)))?.jpeg ?? null;
  } catch (e) {
    if (e instanceof EmbError) return null;
    throw e;
  }
}

async function cachedPreview(path: string): Promise<string | null> {
  if (!/\.(emb|dst)$/i.test(path)) return null;
  const ref = db
    .collection(Collections.designFilePreviews)
    .doc(createHash("sha256").update(path).digest("hex"));
  const saved = await ref.get();
  if (saved.exists) return (saved.data()?.preview as string | null) ?? null;
  const preview = (await makePreview(path))?.toString("base64") ?? null;
  await ref.set({ path, preview });
  return preview;
}

export const getDesignFilePreviews = onCall(
  { memory: "1GiB", timeoutSeconds: 120 },
  async (request) => {
    await assertStaff(request.auth);
    const { paths } = (request.data ?? {}) as { paths?: unknown };
    if (
      !Array.isArray(paths) ||
      paths.length > MAX_PATHS ||
      !paths.every((p) => typeof p === "string" && isDesignFilePath(p))
    ) {
      throw new HttpsError("invalid-argument", "paths must be design files.");
    }
    const waiting = [...new Set(paths as string[])];
    const previews: Record<string, string | null> = {};
    const worker = async () => {
      for (let path = waiting.pop(); path; path = waiting.pop()) {
        try {
          previews[path] = await cachedPreview(path);
        } catch (e) {
          // One missing file must not hide the other pictures.
          logger.warn(`No preview for ${path}`, e);
          previews[path] = null;
        }
      }
    };
    await Promise.all(Array.from({ length: AT_ONCE }, worker));
    return { previews };
  },
);
