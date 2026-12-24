/**
 * reconcilePayments — scheduled safety net, every 30 minutes.
 *
 * Asks Razorpay about orders we never got a final answer for: the app was
 * closed during a UPI payment, or the webhook was missing, disabled or down.
 *   - unpaid orders from the last 24 hours that were in fact paid → finalized
 *   - refunds still in progress → completed, or undone if they failed
 */
import type Razorpay from "razorpay";
import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";

import { Collections, OrderStatus } from "../config/constants";
import {
  RAZORPAY_KEY_SECRET,
  RAZORPAY_KEY_SECRET_LIVE,
  RAZORPAY_KEY_SECRET_TEST,
  SECRETS_ENCRYPTION_KEY,
} from "../config/secrets";
import { db } from "../lib/firebase";
import {
  buildRazorpayClient,
  loadPlatformConfig,
  razorpayErrorMessage,
} from "../lib/razorpay";
import { settleRefund } from "./refundCore";
import { settleOrder } from "./settlePayment";
import type { OrderDoc } from "./types";

const WINDOW_MS = 24 * 60 * 60 * 1000;
/** Younger ones are most likely still being handled by the app itself. */
const GRACE_MS = 10 * 60 * 1000;
const MAX_ORDERS = 200;

export async function reconcile(now: number = Date.now()): Promise<void> {
  const orders = db.collection(Collections.orders);
  const [unpaid, refunding] = await Promise.all([
    orders
      .where("status", "in", [OrderStatus.created, OrderStatus.failed])
      .where("createdAt", ">=", new Date(now - WINDOW_MS).toISOString())
      .orderBy("createdAt", "desc")
      .limit(MAX_ORDERS)
      .get(),
    orders
      .where("status", "==", OrderStatus.refundInitiated)
      .limit(MAX_ORDERS)
      .get(),
  ]);

  const settled = (iso?: string) => !iso || now - Date.parse(iso) >= GRACE_MS;
  const docs = [...unpaid.docs, ...refunding.docs].filter((d) => {
    const o = d.data() as OrderDoc;
    return (
      d.id.startsWith("order_") &&
      settled(
        o.status === OrderStatus.refundInitiated
          ? o.refund?.initiatedAt
          : o.createdAt,
      )
    );
  });

  const clients = new Map<string, { razorpay: Razorpay; prefix: string }>();
  for (const doc of docs) {
    const order = doc.data() as OrderDoc;
    try {
      const mode = order.paymentMode ?? "";
      let client = clients.get(mode);
      if (!client) {
        const cfg = await loadPlatformConfig(order.paymentMode);
        client = {
          razorpay: await buildRazorpayClient(cfg),
          prefix: cfg.invoicePrefix,
        };
        clients.set(mode, client);
      }
      if (order.status === OrderStatus.refundInitiated) {
        await settleRefund(client.razorpay, doc.id, order);
      } else if (
        await settleOrder(client.razorpay, doc.id, order, client.prefix)
      ) {
        logger.warn(`reconcilePayments: recovered paid order ${doc.id}`);
      }
    } catch (e: unknown) {
      // One bad order must not stop the others.
      logger.error(
        `reconcilePayments: ${doc.id}: ${razorpayErrorMessage(e)}`,
      );
    }
  }
}

export const reconcilePayments = onSchedule(
  {
    schedule: "every 30 minutes",
    timeoutSeconds: 300,
    secrets: [
      RAZORPAY_KEY_SECRET,
      RAZORPAY_KEY_SECRET_TEST,
      RAZORPAY_KEY_SECRET_LIVE,
      SECRETS_ENCRYPTION_KEY,
    ],
  },
  async () => reconcile(),
);
