/** What we ask the AI for. Kept apart so wording can be tuned on its own. */
import type { EmbInfo } from "./embFile";

/** Good wording for the garments the app starts with. */
const KNOWN_GARMENTS: Record<string, string> = {
  saree:
    "an elegant silk saree with a matching blouse, the pallu draped over one " +
    "shoulder and spread so its embroidery is visible",
  kurti: "a long straight-cut kurti with matching trousers",
  lehenga: "a flared lehenga skirt with a matching choli and dupatta",
  blouse: "a tailored saree blouse with a plain saree",
  gown: "a floor-length Indian ethnic gown",
};

/** Room for a garment name and details (AiGarment in the admin app). */
const MAX_GARMENT_LENGTH = 200;

const clean = (text: string, max: number) =>
  text.replace(/\s+/g, " ").trim().slice(0, max);

/** Admins add their own garments, so this is a name or a short description. */
export function garmentText(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const text = clean(value, MAX_GARMENT_LENGTH);
  if (!text) return null;
  const known = text.toLowerCase();
  return Object.hasOwn(KNOWN_GARMENTS, known)
    ? KNOWN_GARMENTS[known]
    : `this Indian garment: ${text}`;
}

const MAX_NOTES_LENGTH = 200;

/** [garment] comes from {@link garmentText}. */
export function modelImagePrompt(garment: string, notes: string): string {
  const extra = clean(notes, MAX_NOTES_LENGTH);
  return [
    "Professional fashion catalogue photograph of an adult Indian woman, " +
      `about 30 years old, wearing ${garment}.`,
    "The input image shows an embroidery design. The garment carries exactly " +
      "that embroidery: the same motifs, layout, placement, density and " +
      "thread colours, stitched into the fabric with visible thread texture. " +
      "Do not invent other patterns.",
    "If the input image is a flat drawing on a plain background, use only the " +
      "embroidery and ignore the background and outlines.",
    "Full-length front view, natural standing pose, modest and fully clothed, " +
      "the embroidered area unobstructed and in sharp focus.",
    "Tasteful softly blurred Indian heritage interior background, soft " +
      "natural light, realistic skin and fabric.",
    ...(extra ? [`Additional request: ${extra}.`] : []),
    "One person only. No text, no logo, no watermark.",
  ].join(" ");
}

export function describePrompt(info: EmbInfo): string {
  const colors = info.threadColors.length
    ? ` Thread colours: ${info.threadColors.join(", ")}.`
    : "";
  return (
    "This picture shows an Indian embroidery design sold as a machine " +
    `embroidery file.${colors} Write a product name and description for the ` +
    "shop listing. Describe only what you can see: motifs, layout and where " +
    "it sits on the garment. Do not mention fabric, price, stitch count, " +
    "size, file format or that this is a picture. " +
    'Reply with JSON only: {"name": "2 to 5 words", "description": "2 short ' +
    'sentences in simple English"}'
  );
}

export interface DesignText {
  name: string;
  description: string;
}

/** Models sometimes wrap the JSON in a code block or a sentence. */
export function parseDesignText(reply: string): DesignText | null {
  const json = reply.slice(reply.indexOf("{"), reply.lastIndexOf("}") + 1);
  try {
    const { name, description } = JSON.parse(json) as Record<string, unknown>;
    if (typeof name !== "string" || typeof description !== "string") return null;
    if (!name.trim() || !description.trim()) return null;
    return {
      name: name.trim().slice(0, 80),
      description: description.trim().slice(0, 600),
    };
  } catch {
    return null;
  }
}
