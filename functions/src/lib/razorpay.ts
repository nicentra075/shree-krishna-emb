/**
 * Razorpay client factory + platform-config reader.
 *
 * MODE SELECTION
 * --------------
 * `config/platform.paymentTestMode` (boolean) decides whether we operate in
 * TEST or LIVE mode. The publishable **key id** for the active mode comes from
 * Firestore (`razorpayKeyIdTest` / `razorpayKeyIdLive`, falling back to the
 * legacy single `razorpayKeyId`). The **key secret** for the active mode is
 * resolved in this order:
 *   1. The admin-managed, AES-256-GCM-encrypted secret in `config/secrets`
 *      (`razorpayKeySecretTestEnc` / `razorpayKeySecretLiveEnc`), decrypted with
 *      the `SECRETS_ENCRYPTION_KEY` secret. This is what the settings panel
 *      writes (see payments/setRazorpaySecret) and takes effect with no redeploy.
 *   2. Fallback to the v2 secrets (`RAZORPAY_KEY_SECRET_TEST` /
 *      `RAZORPAY_KEY_SECRET_LIVE`, then legacy `RAZORPAY_KEY_SECRET`) for
 *      installs that still configure secrets via the CLI.
 * Plaintext secrets are NEVER stored in Firestore — only ciphertext.
 *
 * MONEY UNIT
 * ----------
 * Design prices and order docs are integer **RUPEES**. Razorpay's API takes
 * **paise**, so amounts are multiplied by 100 at the API call and nowhere else.
 */
import Razorpay from "razorpay";

import { Collections, Docs } from "../config/constants";
import {
  RAZORPAY_KEY_SECRET,
  RAZORPAY_KEY_SECRET_LIVE,
  RAZORPAY_KEY_SECRET_TEST,
  SECRETS_ENCRYPTION_KEY,
} from "../config/secrets";
import { decryptSecret } from "./crypto";
import { db } from "./firebase";

/** Shape of the fields we read from `config/platform`. */
export interface PlatformConfig {
  platformFeePercent: number;
  gstPercent: number;
  paymentTestMode: boolean;
  /** Publishable key id for the active mode (resolved). */
  keyId: string;
  invoicePrefix: string;
}

interface PlatformConfigDoc {
  platformFeePercent?: number;
  gstPercent?: number;
  platformFeeEnabled?: boolean;
  gstEnabled?: boolean;
  paymentTestMode?: boolean;
  razorpayKeyId?: string;
  razorpayKeyIdTest?: string;
  razorpayKeyIdLive?: string;
  invoicePrefix?: string;
}

/**
 * The publishable key id for a mode. Razorpay decides test-vs-real purely from
 * the key, so a key of the wrong kind is refused: a test key in LIVE mode would
 * hand out paid designs for fake payments, and a live key in TEST mode would
 * charge real money.
 */
export function pickKeyId(
  data: Pick<
    PlatformConfigDoc,
    "razorpayKeyId" | "razorpayKeyIdTest" | "razorpayKeyIdLive"
  >,
  testMode: boolean,
): string {
  const label = testMode ? "TEST" : "LIVE";
  // `||`, not `??`: the admin panel saves a cleared field as "".
  const keyId =
    (testMode ? data.razorpayKeyIdTest : data.razorpayKeyIdLive)?.trim() ||
    data.razorpayKeyId?.trim();
  if (!keyId) {
    throw new Error(`Razorpay ${label} Key ID is not set`);
  }
  const prefix = testMode ? "rzp_test_" : "rzp_live_";
  if (!keyId.startsWith(prefix)) {
    throw new Error(`Razorpay ${label} Key ID must start with ${prefix}`);
  }
  return keyId;
}

/** Readable text for a Razorpay SDK error (it rejects with a plain object). */
export function razorpayErrorMessage(e: unknown): string {
  const err = e as { error?: { description?: string }; message?: string };
  return err?.error?.description || err?.message || "Unknown Razorpay error";
}

/** HTTP status Razorpay answered with; undefined when it never answered. */
export function razorpayErrorStatus(e: unknown): number | undefined {
  return (e as { statusCode?: number } | undefined)?.statusCode;
}

/**
 * Loads and validates `config/platform`. Pass an order's own `paymentMode` to
 * get the keys that order was created with. Throws if the doc or any required
 * field is missing — callers translate this into an HttpsError.
 */
export async function loadPlatformConfig(
  mode?: "test" | "live",
): Promise<PlatformConfig> {
  const snap = await db
    .collection(Collections.config)
    .doc(Docs.configPlatform)
    .get();

  if (!snap.exists) {
    throw new Error("config/platform document is missing");
  }
  const data = snap.data() as PlatformConfigDoc;

  const rawFeePercent = data.platformFeePercent;
  const rawGstPercent = data.gstPercent;
  if (typeof rawFeePercent !== "number" || typeof rawGstPercent !== "number") {
    throw new Error("config/platform is missing fee/gst percentages");
  }

  // A charge applies only when explicitly enabled (default true for older
  // configs) AND its percent is > 0 — mirrors the user app + admin toggles.
  // Effective percents are returned so order math + the frozen snapshot agree.
  const feeEnabled = data.platformFeeEnabled !== false;
  const gstEnabled = data.gstEnabled !== false;
  const platformFeePercent = feeEnabled && rawFeePercent > 0 ? rawFeePercent : 0;
  const gstPercent = gstEnabled && rawGstPercent > 0 ? rawGstPercent : 0;

  // Default safe: TEST.
  const testMode = mode ? mode === "test" : data.paymentTestMode !== false;
  const keyId = pickKeyId(data, testMode);

  return {
    platformFeePercent,
    gstPercent,
    paymentTestMode: testMode,
    keyId,
    invoicePrefix: data.invoicePrefix || "SKE",
  };
}

/** Invoice prefix only — works even while the payment keys are misconfigured. */
export async function loadInvoicePrefix(): Promise<string> {
  const snap = await db
    .collection(Collections.config)
    .doc(Docs.configPlatform)
    .get();
  return (snap.data()?.invoicePrefix as string | undefined) || "SKE";
}

/**
 * Reads + decrypts the admin-managed key secret for `testMode` from
 * `config/secrets`. Returns null if no secret is stored for that mode (so the
 * caller can fall back to the v2 secrets). Throws only if a stored secret
 * exists but cannot be decrypted (wrong/missing SECRETS_ENCRYPTION_KEY).
 */
async function readEncryptedKeySecret(
  testMode: boolean,
): Promise<string | null> {
  const snap = await db
    .collection(Collections.config)
    .doc(Docs.configSecrets)
    .get();
  if (!snap.exists) return null;
  const data = snap.data() as Record<string, unknown>;
  const field = testMode
    ? "razorpayKeySecretTestEnc"
    : "razorpayKeySecretLiveEnc";
  const ciphertext = data[field];
  if (typeof ciphertext !== "string" || ciphertext.length === 0) return null;
  return decryptSecret(ciphertext, SECRETS_ENCRYPTION_KEY.value());
}

/**
 * Resolves the Razorpay key secret for the active mode. Prefers the
 * admin-managed encrypted secret in Firestore; falls back to the v2 secrets
 * (mode-specific, then legacy single `RAZORPAY_KEY_SECRET`).
 */
export async function resolveKeySecret(testMode: boolean): Promise<string> {
  const encrypted = await readEncryptedKeySecret(testMode);
  if (encrypted) return encrypted;

  const modeSecret = testMode
    ? RAZORPAY_KEY_SECRET_TEST.value()
    : RAZORPAY_KEY_SECRET_LIVE.value();
  // Trimmed: secrets piped in from a shell often end with a newline.
  const secret = modeSecret.trim() || RAZORPAY_KEY_SECRET.value().trim();
  if (!secret) {
    throw new Error(
      `Razorpay key secret for ${testMode ? "TEST" : "LIVE"} mode is not set`,
    );
  }
  return secret;
}

/** Builds a Razorpay SDK client for the active mode. */
export async function buildRazorpayClient(
  cfg: PlatformConfig,
): Promise<Razorpay> {
  return new Razorpay({
    key_id: cfg.keyId,
    key_secret: await resolveKeySecret(cfg.paymentTestMode),
  });
}
