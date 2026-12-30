/**
 * Cloudflare Workers AI client. This is the only file that knows which AI
 * service is used; replace it to change provider.
 *
 * Free allowance: 10,000 Neurons a day, reset at 00:00 UTC. On the Workers
 * Free plan calls fail after that instead of being charged.
 * https://developers.cloudflare.com/workers-ai/platform/pricing/
 */
import { logger } from "firebase-functions/v2";
import { HttpsError } from "firebase-functions/v2/https";

/**
 * About 125 Neurons a picture. "@cf/black-forest-labs/flux-2-klein-9b" takes
 * the same inputs and looks better, but costs about 1,545 (6 free a day).
 */
const IMAGE_MODEL = "@cf/black-forest-labs/flux-2-klein-4b";
/** About 20 Neurons a call. */
const TEXT_MODEL = "@cf/google/gemma-4-26b-a4b-it";

/** Reference pictures must be smaller than 512x512. */
export const MAX_INPUT_PX = 511;
/** 3:4 portrait, just under the 1 megapixel minimum that is charged. */
const OUTPUT = { width: 864, height: 1152 };

export interface AiAccount {
  accountId: string;
  token: string;
}

interface AiReply {
  success?: boolean;
  errors?: Array<{ code?: number; message?: string }>;
  result?: {
    image?: string;
    choices?: Array<{ message?: { content?: string | null } }>;
  };
}

/** Turns an AI service error into something the admin can act on. */
export function aiError(status: number, message: string): HttpsError {
  if (/neurons|daily free allocation/i.test(message)) {
    return new HttpsError(
      "resource-exhausted",
      "Today's free AI limit is used up. It resets at 5:30 AM India time.",
    );
  }
  if (/flagged|nsfw|safety|moderation/i.test(message)) {
    return new HttpsError(
      "invalid-argument",
      "The AI service refused this picture. Try a different photo or notes.",
    );
  }
  if (status === 401 || status === 403) {
    return new HttpsError(
      "failed-precondition",
      "The AI service rejected our key. Check the Cloudflare account ID and " +
        "token saved on the server.",
    );
  }
  return new HttpsError(
    "unavailable",
    "The AI service is busy right now. Please try again in a minute.",
  );
}

async function run(
  account: AiAccount,
  model: string,
  body: FormData | string,
): Promise<NonNullable<AiReply["result"]>> {
  let status = 0;
  let reply: AiReply = {};
  try {
    const response = await fetch(
      `https://api.cloudflare.com/client/v4/accounts/${account.accountId.trim()}/ai/run/${model}`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${account.token.trim()}`,
          // fetch adds the multipart boundary itself for a FormData body.
          ...(typeof body === "string"
            ? { "Content-Type": "application/json" }
            : {}),
        },
        body,
        signal: AbortSignal.timeout(90_000),
      },
    );
    status = response.status;
    reply = (await response.json()) as AiReply;
  } catch (e) {
    logger.error(`AI service unreachable (${model}, HTTP ${status})`, e);
    throw aiError(status, "");
  }
  if (status !== 200 || !reply.success || !reply.result) {
    const message = (reply.errors ?? [])
      .map((e) => `${e.code ?? ""} ${e.message ?? ""}`)
      .join("; ");
    logger.error(`AI service error (${model}, HTTP ${status}): ${message}`);
    throw aiError(status, message);
  }
  return reply.result;
}

/** Draws a new picture from [reference] (a JPEG within MAX_INPUT_PX). */
export async function drawImage(
  account: AiAccount,
  prompt: string,
  reference: Buffer,
): Promise<Buffer> {
  const form = new FormData();
  form.append("prompt", prompt);
  form.append("width", String(OUTPUT.width));
  form.append("height", String(OUTPUT.height));
  form.append(
    "input_image_0",
    new Blob([new Uint8Array(reference)], { type: "image/jpeg" }),
    "design.jpg",
  );
  const { image } = await run(account, IMAGE_MODEL, form);
  if (!image) throw aiError(200, "");
  return Buffer.from(image, "base64");
}

/** Asks [prompt] about [picture] (a JPEG) and returns the reply text. */
export async function askAboutImage(
  account: AiAccount,
  prompt: string,
  picture: Buffer,
): Promise<string> {
  const result = await run(
    account,
    TEXT_MODEL,
    JSON.stringify({
      messages: [
        {
          role: "user",
          content: [
            { type: "text", text: prompt },
            {
              type: "image_url",
              image_url: {
                url: `data:image/jpeg;base64,${picture.toString("base64")}`,
              },
            },
          ],
        },
      ],
      max_completion_tokens: 1024,
      temperature: 0.4,
      chat_template_kwargs: { enable_thinking: false },
    }),
  );
  return result.choices?.[0]?.message?.content ?? "";
}
