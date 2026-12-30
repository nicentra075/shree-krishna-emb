/** Which stored pictures the AI functions may read. */

/** Flat, publicly readable catalog images only; never designs/{id}/original. */
const CATALOG_IMAGE = /^(media|designs)\/[^/]+$/;

/**
 * Storage path of a catalog image from its Firebase link, or null for anything
 * else. The server never opens the link itself, so it can't be pointed at
 * another address.
 */
export function imagePathFromUrl(url: unknown): string | null {
  if (typeof url !== "string") return null;
  try {
    const parsed = new URL(url);
    if (parsed.hostname !== "firebasestorage.googleapis.com") return null;
    const path = decodeURIComponent(parsed.pathname.split("/o/")[1] ?? "");
    return CATALOG_IMAGE.test(path) ? path : null;
  } catch {
    return null;
  }
}
