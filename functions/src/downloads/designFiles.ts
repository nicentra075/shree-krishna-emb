/**
 * Paid design files: who may download them, and how links are handed out.
 *
 * Design documents are readable by every signed-in user, so they hold only the
 * Storage PATH of each file, never a link. A buyer asks for links; each request
 * creates a `download_links/{random token}` document that expires, and the
 * downloadDesignFile endpoint streams the files that document lists.
 */
import { randomBytes } from "node:crypto";
import type { Firestore } from "firebase-admin/firestore";

import { Collections } from "../config/constants";

/** Only this folder is ever served, whatever a design document claims. */
export const DESIGN_FILES_PREFIX = "design_files/";
/** Long enough for a phone download that waits for a network connection. */
export const LINK_TTL_MS = 24 * 60 * 60 * 1000;

export interface DesignFileEntry {
  format?: string;
  name?: string;
  url?: string;
  path?: string;
  sizeBytes?: number;
}

export interface DownloadLink {
  index: number;
  format: string;
  name: string;
  url: string;
}

/** The parts of a Storage bucket used here, so tests can fake them. */
export interface FileBucket {
  getFiles(query: { prefix: string }): Promise<
    [
      Array<{
        name: string;
        metadata: { metadata?: Record<string, unknown> };
        setMetadata(m: {
          metadata: Record<string, string | null>;
        }): Promise<unknown>;
      }>,
      ...unknown[],
    ]
  >;
}

/** Path of a design file from a Firebase Storage URL; null for other URLs. */
export function pathFromUrl(url: string | undefined): string | null {
  try {
    const parsed = new URL(url ?? "");
    if (parsed.hostname !== "firebasestorage.googleapis.com") return null;
    const encoded = parsed.pathname.split("/o/")[1];
    const path = decodeURIComponent(encoded ?? "");
    return isDesignFilePath(path) ? path : null;
  } catch {
    return null;
  }
}

export function isDesignFilePath(path: unknown): path is string {
  return (
    typeof path === "string" &&
    path.startsWith(DESIGN_FILES_PREFIX) &&
    path.length > DESIGN_FILES_PREFIX.length
  );
}

function resolvePath(file: DesignFileEntry): string | null {
  return isDesignFilePath(file.path) ? file.path : pathFromUrl(file.url);
}

/** Links for an owned design, or null when the caller doesn't own it. */
export async function createDownloadLinks(
  db: Firestore,
  uid: string,
  designId: string,
  endpoint: string,
  now: number = Date.now(),
): Promise<DownloadLink[] | null> {
  const [purchase, design] = await db.getAll(
    db
      .collection(Collections.users)
      .doc(uid)
      .collection(Collections.purchases)
      .doc(designId),
    db.collection(Collections.designs).doc(designId),
  );
  if (!purchase.exists) return null;

  const files = (design.get("designFiles") ?? []) as DesignFileEntry[];
  const token = randomBytes(32).toString("hex");
  const paths: string[] = [];
  const links: DownloadLink[] = [];
  files.forEach((file, index) => {
    const path = resolvePath(file);
    // Files hosted elsewhere have no path; their own URL is all there is.
    if (!path && !file.url) return;
    let url = file.url ?? "";
    if (path) {
      url = `${endpoint}?t=${token}&i=${paths.length}`;
      paths.push(path);
    }
    links.push({
      index,
      format: file.format ?? "",
      name: file.name ?? "",
      url,
    });
  });
  if (paths.length === 0) return links;

  const collection = db.collection(Collections.downloadLinks);
  const mine = await collection.where("uid", "==", uid).get();
  const batch = db.batch();
  mine.docs
    .filter((d) => (d.get("expiresAt") as number) < now)
    .slice(0, 400)
    .forEach((d) => batch.delete(d.ref));
  batch.set(collection.doc(token), {
    uid,
    designId,
    paths,
    expiresAt: now + LINK_TTL_MS,
  });
  await batch.commit();
  return links;
}

/** The Storage path a link points to, or null if it is invalid or expired. */
export async function resolveLink(
  db: Firestore,
  token: unknown,
  index: unknown,
  now: number = Date.now(),
): Promise<string | null> {
  if (typeof token !== "string" || !/^[0-9a-f]{64}$/.test(token)) return null;
  if (typeof index !== "string" || !/^\d{1,4}$/.test(index)) return null;
  const snap = await db.collection(Collections.downloadLinks).doc(token).get();
  if (!snap.exists || (snap.get("expiresAt") as number) < now) return null;
  const path = (snap.get("paths") as string[])[Number(index)];
  return isDesignFilePath(path) ? path : null;
}

/**
 * Locks files published with permanent links: switches the old links off, then
 * replaces them with paths in every design. Safe to run again at any time.
 */
export async function protectDesignFiles(
  db: Firestore,
  bucket: FileBucket,
): Promise<{ designs: number; files: number }> {
  // Links first: a design keeps its URL until this worked, so a failure here
  // is picked up by the next run.
  const [stored] = await bucket.getFiles({ prefix: DESIGN_FILES_PREFIX });
  const linked = stored.filter(
    (f) => f.metadata.metadata?.firebaseStorageDownloadTokens,
  );
  for (let i = 0; i < linked.length; i += 20) {
    await Promise.all(
      linked.slice(i, i + 20).map((f) =>
        f.setMetadata({ metadata: { firebaseStorageDownloadTokens: null } }),
      ),
    );
  }

  const exposed = (data: FirebaseFirestore.DocumentData | undefined) =>
    ((data?.designFiles ?? []) as DesignFileEntry[]).some(
      (f) => f.url && resolvePath(f),
    );
  const snap = await db.collection(Collections.designs).get();
  let designs = 0;
  for (const doc of snap.docs.filter((d) => exposed(d.data()))) {
    await db.runTransaction(async (tx) => {
      const fresh = await tx.get(doc.ref);
      if (!exposed(fresh.data())) return;
      const files = fresh.get("designFiles") as DesignFileEntry[];
      tx.update(doc.ref, {
        designFiles: files.map((file) => {
          const path = resolvePath(file);
          if (!path) return file;
          const { url: _url, ...rest } = file;
          return { ...rest, path };
        }),
      });
    });
    designs++;
  }
  return { designs, files: linked.length };
}
