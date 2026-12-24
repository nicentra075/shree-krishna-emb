/**
 * initiateRefund — onCall, ADMIN only (request.auth.token.role === 'admin').
 *
 * Input:  { orderId, reason }
 * Output: { success: true, refundId, status }
 *
 * The order is moved 'paid' → 'refund_initiated' BEFORE Razorpay is called, so a
 * double click or a second admin can never refund twice, and a crash half-way is
 * picked up by the reconcile job. If Razorpay refuses, the order goes back to
 * 'paid'. Downloads are revoked once Razorpay accepts. The final 'refunded' step
 * comes from the webhook (refund.processed) or the reconcile job.
 */
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";

import { ActivityType, Collections, OrderStatus } from "../config/constants";
import {
  RAZORPAY_KEY_SECRET,
  RAZORPAY_KEY_SECRET_LIVE,
  RAZORPAY_KEY_SECRET_TEST,
  SECRETS_ENCRYPTION_KEY,
} from "../config/secrets";
import { assertAdmin } from "../lib/auth";
import { db } from "../lib/firebase";
import {
  buildRazorpayClient,
  loadPlatformConfig,
  razorpayErrorMessage,
} from "../lib/razorpay";
import { nowIso } from "../utils/dates";
import { addActivity } from "../utils/activity";
import {
  completeRefund,
  findRefund,
  revertRefund,
  revokePurchases,
} from "./refundCore";
import type { OrderDoc, OrderRefund } from "./types";

interface RefundInput {
  orderId?: string;
  reason?: string;
}

export const initiateRefund = onCall(
  {
    secrets: [
      RAZORPAY_KEY_SECRET,
      RAZORPAY_KEY_SECRET_TEST,
      RAZORPAY_KEY_SECRET_LIVE,
      SECRETS_ENCRYPTION_KEY,
    ],
  },
  async (request) => {
    await assertAdmin(request.auth);
    const auth = request.auth!;

    const { orderId, reason } = (request.data ?? {}) as RefundInput;
    if (!orderId) {
      throw new HttpsError("invalid-argument", "orderId is required.");
    }
    const refundReason = reason ?? "Refund initiated by admin";

    // ---- Claim the order: paid → refund_initiated --------------------------
    const orderRef = db.collection(Collections.orders).doc(orderId);
    const order = await db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (!snap.exists) {
        throw new HttpsError("not-found", "Order not found.");
      }
      const o = snap.data() as OrderDoc;
      if (o.status !== OrderStatus.paid) {
        throw new HttpsError(
          "failed-precondition",
          `Only paid orders can be refunded (current status: ${o.status}).`,
        );
      }
      // Demo and free orders never moved real money through a Razorpay order.
      if (!o.razorpayPaymentId || !orderId.startsWith("order_")) {
        throw new HttpsError(
          "failed-precondition",
          "Order has no captured payment to refund.",
        );
      }
      const refund: OrderRefund = {
        refundId: "",
        amount: o.totalAmount,
        reason: refundReason,
        initiatedBy: auth.uid,
        initiatedAt: nowIso(),
        status: OrderStatus.refundInitiated,
      };
      tx.update(orderRef, { status: OrderStatus.refundInitiated, refund });
      return o;
    });
    const paymentId = order.razorpayPaymentId!;

    // ---- Razorpay refund (amount in paise — full order) --------------------
    let razorpay;
    try {
      razorpay = await buildRazorpayClient(
        await loadPlatformConfig(order.paymentMode),
      );
    } catch (e: unknown) {
      await revertRefund(orderId);
      throw new HttpsError("failed-precondition", (e as Error).message);
    }

    let refund: { id: string; status: string; amountPaise: number };
    try {
      const created = await razorpay.payments.refund(paymentId, {
        amount: order.totalAmount * 100, // rupees → paise
        speed: "normal",
        notes: { reason: refundReason, orderId, initiatedBy: auth.uid },
      });
      refund = {
        id: created.id,
        status: created.status,
        amountPaise: order.totalAmount * 100,
      };
    } catch (e: unknown) {
      const message = razorpayErrorMessage(e);
      logger.error(`initiateRefund: ${orderId}: ${message}`);
      // The answer may have been lost, or the refund made in the dashboard:
      // ask Razorpay before telling the admin that nothing happened.
      let existing;
      try {
        existing = await findRefund(razorpay, paymentId);
      } catch {
        throw new HttpsError(
          "unavailable",
          "Razorpay could not be reached. The refund status will be checked " +
            "again automatically within an hour.",
        );
      }
      const isFull =
        existing !== null &&
        existing.status !== "failed" &&
        existing.amountPaise >= order.totalAmount * 100;
      if (!existing || !isFull) {
        await revertRefund(orderId);
        throw new HttpsError(
          "failed-precondition",
          `Razorpay refund failed: ${message}`,
        );
      }
      refund = existing;
    }

    // ---- Record it + revoke downloads --------------------------------------
    // Only the id: the webhook may already have moved the order to 'refunded'.
    const batch = db.batch();
    batch.update(orderRef, { "refund.refundId": refund.id });
    // NOTE: stats.pendingRefunds is owned by the onOrderWrite trigger.
    addActivity(db, batch, {
      type: ActivityType.refundInitiated,
      message: `Refund initiated for order ${orderId}`,
      refId: orderId,
      actorId: auth.uid,
      actorName: (auth.token.name as string | undefined) ?? "admin",
      metadata: { amount: order.totalAmount, reason: refundReason },
    });
    await batch.commit();
    await revokePurchases(orderId, order);
    if (refund.status === "processed") await completeRefund(orderId, refund);

    return {
      success: true,
      refundId: refund.id,
      status:
        refund.status === "processed"
          ? OrderStatus.refunded
          : OrderStatus.refundInitiated,
    };
  },
);
