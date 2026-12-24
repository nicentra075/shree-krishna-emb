/**
 * razorpayWebhook — onRequest (HTTPS), no auth (Razorpay → us).
 *
 * Verifies the `X-Razorpay-Signature` header against the RAW request body
 * using RAZORPAY_WEBHOOK_SECRET (HMAC-SHA256), then handles events:
 *   - payment.captured / order.paid → finalizeOrder() (idempotent source of
 *     truth; safety net if the client dies mid-flow)
 *   - payment.failed               → mark order 'failed' (one ATTEMPT failed;
 *                                    a later attempt can still pay the order)
 *   - refund.processed             → mark order 'refunded', revoke the designs
 *   - refund.failed                → back to 'paid', designs restored
 * Responds 200 quickly; non-2xx makes Razorpay retry, and it DISABLES a webhook
 * that keeps failing — so events that can never succeed are answered with 200.
 *
 * IMPORTANT: signature must be computed over the EXACT raw bytes Razorpay sent.
 * firebase-functions v2 exposes the unparsed buffer as `request.rawBody`.
 */
import { createHmac, timingSafeEqual } from "node:crypto";

import { onRequest, type Request } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";

import { Collections, OrderStatus } from "../config/constants";
import { RAZORPAY_WEBHOOK_SECRET } from "../config/secrets";
import { db } from "../lib/firebase";
import { loadInvoicePrefix } from "../lib/razorpay";
import { finalizeOrder, OrderNotFoundError } from "./finalizeOrder";
import { completeRefund, revertRefund } from "./refundCore";
import { coversOrder, type PaymentLike } from "./settlePayment";
import type { OrderDoc } from "./types";

function verifyWebhookSignature(
  rawBody: Buffer,
  signature: string,
  secret: string,
): boolean {
  const expected = createHmac("sha256", secret)
    .update(rawBody)
    .digest("hex");
  const a = Buffer.from(expected, "utf8");
  const b = Buffer.from(signature, "utf8");
  if (a.length !== b.length) return false;
  return timingSafeEqual(a, b);
}

/** Marks an order 'failed' (only from 'created' — never clobber a paid order). */
async function markOrderFailed(orderId: string): Promise<void> {
  const ref = db.collection(Collections.orders).doc(orderId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const order = snap.data() as OrderDoc;
    if (order.status !== OrderStatus.created) return;
    tx.update(ref, { status: OrderStatus.failed });
  });
}

async function handleCaptured(
  orderId: string,
  payment: PaymentLike,
): Promise<void> {
  const snap = await db.collection(Collections.orders).doc(orderId).get();
  if (!snap.exists) throw new OrderNotFoundError(orderId);
  if (!coversOrder(snap.data() as OrderDoc, payment)) {
    logger.error(`Order ${orderId}: payment ${payment.id} amount mismatch`);
    return;
  }
  await finalizeOrder(orderId, payment.id, await loadInvoicePrefix());
}

/** Only a full refund ends the order; a partial one keeps the designs. */
async function handleRefunded(
  orderId: string,
  refund: { id: string; amount: number },
): Promise<void> {
  const snap = await db.collection(Collections.orders).doc(orderId).get();
  if (!snap.exists) throw new OrderNotFoundError(orderId);
  const order = snap.data() as OrderDoc;
  if (Number(refund.amount) < order.totalAmount * 100) {
    logger.warn(`Order ${orderId}: partial refund ${refund.id}, still paid`);
    return;
  }
  await completeRefund(orderId, {
    id: refund.id,
    amountPaise: Number(refund.amount),
  });
}

async function orderIdForPayment(
  paymentId: string,
): Promise<string | undefined> {
  const snap = await db
    .collection(Collections.orders)
    .where("razorpayPaymentId", "==", paymentId)
    .limit(1)
    .get();
  return snap.docs[0]?.id;
}

export const razorpayWebhook = onRequest(
  { secrets: [RAZORPAY_WEBHOOK_SECRET] },
  async (req: Request, res) => {
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    const signature = req.headers["x-razorpay-signature"];
    const rawBody = req.rawBody;
    if (typeof signature !== "string" || !rawBody) {
      logger.warn("razorpayWebhook: missing signature or raw body");
      res.status(400).send("Bad Request");
      return;
    }

    const secret = RAZORPAY_WEBHOOK_SECRET.value().trim();
    if (!secret) {
      // An empty secret would accept signatures anyone can compute.
      logger.error("razorpayWebhook: RAZORPAY_WEBHOOK_SECRET is not set");
      res.status(500).send("Not configured");
      return;
    }
    if (!verifyWebhookSignature(rawBody, signature, secret)) {
      logger.warn("razorpayWebhook: signature verification failed");
      res.status(401).send("Invalid signature");
      return;
    }

    let event: {
      event?: string;
      payload?: {
        payment?: { entity?: PaymentLike };
        order?: { entity?: { id?: string } };
        refund?: {
          entity?: { id: string; amount: number; payment_id?: string };
        };
      };
    };
    try {
      event = JSON.parse(rawBody.toString("utf8"));
    } catch {
      res.status(400).send("Invalid JSON");
      return;
    }

    const eventType = event.event ?? "";
    const paymentEntity = event.payload?.payment?.entity;
    const refundEntity = event.payload?.refund?.entity;

    try {
      const orderId =
        paymentEntity?.order_id ||
        event.payload?.order?.entity?.id ||
        (refundEntity?.payment_id
          ? await orderIdForPayment(refundEntity.payment_id)
          : undefined);

      switch (eventType) {
        case "payment.captured":
        case "order.paid": {
          if (orderId && paymentEntity?.id) {
            await handleCaptured(orderId, paymentEntity);
          }
          break;
        }
        case "payment.failed": {
          if (orderId) {
            await markOrderFailed(orderId);
          }
          break;
        }
        case "refund.processed": {
          if (orderId && refundEntity) {
            await handleRefunded(orderId, refundEntity);
          }
          break;
        }
        case "refund.failed": {
          if (orderId) {
            await revertRefund(orderId);
          }
          break;
        }
        default:
          // Unhandled event types are acknowledged (200) but ignored.
          logger.info(`razorpayWebhook: ignoring event ${eventType}`);
      }
    } catch (e: unknown) {
      if (e instanceof OrderNotFoundError) {
        // Another website/app on the same Razorpay account: not ours to handle.
        logger.warn(`razorpayWebhook: ${eventType}: ${e.message}`);
        res.status(200).send("ignored");
        return;
      }
      // Log and return 500 so Razorpay retries — finalize is idempotent.
      logger.error(`razorpayWebhook: handler error for ${eventType}`, e);
      res.status(500).send("Handler error");
      return;
    }

    res.status(200).send("ok");
  },
);
