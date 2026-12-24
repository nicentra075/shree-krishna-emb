/**
 * Paid design file downloads.
 *   getDesignDownloadLinks (onCall)    buyer only: temporary links
 *   downloadDesignFile     (onRequest) streams one file for a valid link
 *   protectDesignFiles     (onCall)    admin only: lock files published before
 */
import { pipeline } from "node:stream/promises";
import { getStorage } from "firebase-admin/storage";
import { logger } from "firebase-functions/v2";
import { HttpsError, onCall, onRequest } from "firebase-functions/v2/https";

import { REGION } from "../config/constants";
import { assertAdmin } from "../lib/auth";
import { db } from "../lib/firebase";
import * as designFiles from "./designFiles";

export const getDesignDownloadLinks = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in required.");
  const { designId } = (request.data ?? {}) as { designId?: unknown };
  if (
    typeof designId !== "string" ||
    designId.length === 0 ||
    designId.includes("/")
  ) {
    throw new HttpsError("invalid-argument", "designId is required.");
  }
  const files = await designFiles.createDownloadLinks(
    db,
    uid,
    designId,
    `https://${REGION}-${process.env.GCLOUD_PROJECT}.cloudfunctions.net/downloadDesignFile`,
  );
  if (!files) {
    throw new HttpsError("permission-denied", "You don't own this design.");
  }
  return { files };
});

export const downloadDesignFile = onRequest(
  { timeoutSeconds: 540 },
  async (req, res) => {
    if (req.method !== "GET") {
      res.status(405).end();
      return;
    }
    const path = await designFiles.resolveLink(db, req.query.t, req.query.i);
    if (!path) {
      res.status(403).send("This download link is invalid or has expired.");
      return;
    }
    const file = getStorage().bucket().file(path);
    const [exists] = await file.exists();
    if (!exists) {
      logger.error(`Design file is missing in Storage: ${path}`);
      res.status(404).send("File not found.");
      return;
    }
    const [meta] = await file.getMetadata();
    const size = Number(meta.size ?? 0);
    // Lets a phone resume a download that was interrupted.
    const match = /^bytes=(\d+)-$/.exec(req.get("range") ?? "");
    const start = match ? Number(match[1]) : 0;
    if (match && start >= size) {
      res.status(416).set("Content-Range", `bytes */${size}`).end();
      return;
    }
    if (match) {
      res.status(206).set("Content-Range", `bytes ${start}-${size - 1}/${size}`);
    }
    res.set({
      "Accept-Ranges": "bytes",
      "Cache-Control": "private, no-store",
      "Content-Length": String(size - start),
      "Content-Type": "application/octet-stream",
    });
    try {
      await pipeline(file.createReadStream({ start }), res);
    } catch (e) {
      // Usually the phone lost its connection; it resumes by itself.
      logger.warn(`Design file download interrupted: ${path}`, e);
      res.destroy();
    }
  },
);

export const protectDesignFiles = onCall(
  { timeoutSeconds: 540 },
  async (request) => {
    await assertAdmin(request.auth);
    const result = await designFiles.protectDesignFiles(
      db,
      getStorage().bucket() as unknown as designFiles.FileBucket,
    );
    logger.info("protectDesignFiles", result);
    return result;
  },
);
