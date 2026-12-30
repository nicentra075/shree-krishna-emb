/**
 * AI help for the Add Design form. Staff (admin or designer) only.
 *   readDesignFile     (onCall) EMB file -> facts, preview, name, description
 *   generateModelImage (onCall) design picture -> woman wearing the garment
 *   getDesignFilePreviews      see filePreviews.ts (uses no AI)
 *
 * Neither saves anything to the catalog: the app shows the result and uploads
 * the picture only after the person approves it.
 */
import { logger } from "firebase-functions/v2";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import sharp from "sharp";

import {
  CLOUDFLARE_ACCOUNT_ID,
  CLOUDFLARE_AI_TOKEN,
} from "../config/secrets";
import { isDesignFilePath } from "../downloads/designFiles";
import { assertStaff } from "../lib/auth";
import { db } from "../lib/firebase";
import { type AiAccount, askAboutImage, drawImage } from "./cloudflare";
import { EmbError, type EmbInfo, readEmb } from "./embFile";
import {
  describePrompt,
  garmentText,
  modelImagePrompt,
  parseDesignText,
} from "./prompts";
import { previewOf, readStored, toReference } from "./pictures";
import { imagePathFromUrl } from "./sources";
import { withDailyLimit } from "./usage";

const options = {
  secrets: [CLOUDFLARE_ACCOUNT_ID, CLOUDFLARE_AI_TOKEN],
  memory: "1GiB" as const,
  timeoutSeconds: 120,
};

const account = (): AiAccount => ({
  accountId: CLOUDFLARE_ACCOUNT_ID.value(),
  token: CLOUDFLARE_AI_TOKEN.value(),
});

async function photoFromUrl(url: unknown): Promise<Buffer | null> {
  if (url === undefined || url === null || url === "") return null;
  const path = imagePathFromUrl(url);
  if (!path) {
    throw new HttpsError(
      "invalid-argument",
      "Upload the photo first. Pictures linked from other websites can't be used.",
    );
  }
  return toReference(sharp(await readStored(path)));
}

async function readEmbAt(path: unknown): Promise<EmbInfo> {
  if (typeof path !== "string" || !isDesignFilePath(path)) {
    throw new HttpsError("invalid-argument", "Choose an EMB file first.");
  }
  if (!path.toLowerCase().endsWith(".emb")) {
    throw new HttpsError(
      "invalid-argument",
      "Only EMB files can be read for now.",
    );
  }
  try {
    return readEmb(await readStored(path));
  } catch (e) {
    if (e instanceof EmbError) {
      throw new HttpsError("invalid-argument", e.message);
    }
    throw e;
  }
}

export const readDesignFile = onCall(options, async (request) => {
  const uid = await assertStaff(request.auth);
  const { filePath, photoUrl } = (request.data ?? {}) as Record<string, unknown>;

  const info = await readEmbAt(filePath);
  const preview = await previewOf(info);
  const picture = (await photoFromUrl(photoUrl)) ?? preview?.jpeg ?? null;

  // The facts don't need AI, so an AI problem must not lose them.
  let text = null;
  let aiNote: string | null = null;
  if (picture) {
    try {
      text = await withDailyLimit(db, uid, "text", async () =>
        parseDesignText(
          await askAboutImage(account(), describePrompt(info), picture),
        ),
      );
      if (!text) aiNote = "The AI could not write a name and description.";
    } catch (e) {
      if (!(e instanceof HttpsError)) logger.error("AI text failed", e);
      aiNote =
        e instanceof HttpsError
          ? e.message
          : "The AI could not write a name and description.";
    }
  }

  return {
    title: info.title,
    stitchCount: info.stitchCount,
    colorCount: info.colorCount,
    heightMm: info.heightMm,
    widthMm: info.widthMm,
    threadColors: info.threadColors,
    previewBase64: preview?.jpeg.toString("base64") ?? null,
    previewIsClear: preview?.isClear ?? false,
    suggestedName: text?.name ?? null,
    suggestedDescription: text?.description ?? null,
    aiNote,
  };
});

export const generateModelImage = onCall(options, async (request) => {
  const uid = await assertStaff(request.auth);
  const { notes, photoUrl, filePath, ...data } = (request.data ??
    {}) as Record<string, unknown>;
  const garment = garmentText(data.garment);
  if (!garment) {
    throw new HttpsError("invalid-argument", "Choose a garment first.");
  }

  let reference = await photoFromUrl(photoUrl);
  if (!reference) {
    if (!filePath) {
      throw new HttpsError("invalid-argument", "Choose a design photo first.");
    }
    const preview = await previewOf(await readEmbAt(filePath));
    if (!preview?.isClear) {
      throw new HttpsError(
        "failed-precondition",
        "The picture inside this EMB file is too small. Add a design photo.",
      );
    }
    reference = preview.jpeg;
  }

  const design = reference;
  return withDailyLimit(db, uid, "image", async () => {
    const drawn = await drawImage(
      account(),
      modelImagePrompt(garment, typeof notes === "string" ? notes : ""),
      design,
    );
    const jpeg = await sharp(drawn).jpeg({ quality: 90 }).toBuffer();
    return { imageBase64: jpeg.toString("base64") };
  });
});
