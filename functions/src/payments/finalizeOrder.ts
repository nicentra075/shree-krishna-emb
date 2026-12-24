/**
 * finalizeOrder — shared, idempotent order-completion core.
 *
 * Called by verifyRazorpayPayment, razorpayWebhook, the reconcile job and the
 * free-design claim. It is the single place that turns an unpaid order into a
 * `paid` one.
 *
 * EVERYTHING (status, invoice number, purchases, counters, cart) is written in
 * ONE transaction: a crash can never leave an order `paid` without the buyer
 * owning the designs, and concurrent calls can never finalize twice.
 *
 * Money on order docs is integer RUPEES (see createRazorpayOrder).
 */
import { FieldValue } from "firebase-admin/firestore";
import { logger } from "firebase-functions/v2";

import { ActivityType, Collections, OrderStatus } from "../config/constants";
import { db } from "../lib/firebase";
import { addActivity } from "../utils/activity";
import { nowIso, todayKey } from "../utils/dates";
import type { CartDoc, OrderDoc } from "./types";

export interface FinalizeResult {
  /** true if THIS call performed the finalize; false if it was already done. */
  finalized: boolean;
  /** Order status after the call ('paid' unless it was since refunded). */
  status: OrderDoc["status"];
  invoiceNumber: string;
  purchasedDesignIds: string[];
}

/** The order does not exist here, so retrying can never help. */
export class OrderNotFoundError extends Error {
  constructor(orderId: string) {
    super(`Order ${orderId} not found`);
  }
}

/**
 * A `failed` order can still be paid: Razorpay reports every failed ATTEMPT,
 * and the buyer may then pay the same order with another card or UPI app.
 */
export function canFinalize(status: OrderDoc["status"]): boolean {
  return status === OrderStatus.created || status === OrderStatus.failed;
}

/**
 * Test-key orders use their own invoice sequence, so they never leave holes in
 * the real (GST) one.
 */
export function invoiceSequence(
  prefix: string,
  year: number,
  isTest: boolean,
): { counterId: string; format: (seq: number) => string } {
  const head = isTest ? `TEST-${prefix}` : prefix;
  return {
    counterId: isTest ? `invoice_test_${year}` : `invoice_${year}`,
    format: (seq) => `${head}-${year}-${String(seq).padStart(5, "0")}`,
  };
}

/**
 * @param orderId           the order doc id (== Razorpay order id)
 * @param razorpayPaymentId captured payment id ('' for free orders)
 * @param invoicePrefix     from config/platform (e.g. 'SKE')
 */
export async function finalizeOrder(
  orderId: string,
  razorpayPaymentId: string,
  invoicePrefix: string,
): Promise<FinalizeResult> {
  const orderRef = db.collection(Collections.orders).doc(orderId);
  // IST year drives invoice numbering (matches statsDaily IST day keys).
  const year = Number(todayKey().slice(0, 4));

  return db.runTransaction(async (tx): Promise<FinalizeResult> => {
    // ---- Reads (a Firestore transaction needs all of them first) -----------
    const orderSnap = await tx.get(orderRef);
    if (!orderSnap.exists) throw new OrderNotFoundError(orderId);
    const order = orderSnap.data() as OrderDoc;
    const purchasedDesignIds = order.items.map((i) => i.designId);

    if (!canFinalize(order.status)) {
      if (
        order.razorpayPaymentId &&
        razorpayPaymentId &&
        order.razorpayPaymentId !== razorpayPaymentId
      ) {
        logger.error(
          `Order ${orderId} was paid twice (${order.razorpayPaymentId}, ` +
            `${razorpayPaymentId}). Refund one payment in Razorpay.`,
        );
      }
      return {
        finalized: false,
        status: order.status,
        invoiceNumber: order.invoiceNumber ?? "",
        purchasedDesignIds,
      };
    }

    const isFree = order.totalAmount <= 0;
    const sequence = invoiceSequence(
      invoicePrefix,
      year,
      order.paymentMode === "test",
    );
    const counterRef = db
      .collection(Collections.counters)
      .doc(sequence.counterId);
    const userRef = db.collection(Collections.users).doc(order.userId);
    const cartRef = db.collection(Collections.carts).doc(order.userId);
    const [counterSnap, userSnap, cartSnap, ...designSnaps] = await tx.getAll(
      counterRef,
      userRef,
      cartRef,
      ...purchasedDesignIds.map((id) =>
        db.collection(Collections.designs).doc(id),
      ),
    );

    // ---- Order -------------------------------------------------------------
    // Free claims are not sales, so they take no invoice number.
    let invoiceNumber = "";
    if (!isFree) {
      const seq = ((counterSnap.data()?.seq as number | undefined) ?? 0) + 1;
      invoiceNumber = sequence.format(seq);
      tx.set(counterRef, { seq, year, updatedAt: nowIso() }, { merge: true });
    }

    // D2 (designer role): which design authors earned what from this order.
    // Missing/legacy designs fall back to authorId 'platform'.
    const designs = new Map(designSnaps.map((s) => [s.id, s]));
    const ownerTotals: Record<string, number> = {};
    for (const item of order.items) {
      const author =
        (designs.get(item.designId)?.data()?.authorId as string | undefined) ??
        "platform";
      ownerTotals[author] = (ownerTotals[author] ?? 0) + item.price;
    }

    const paidAt = nowIso();
    tx.update(orderRef, {
      status: OrderStatus.paid,
      ...(razorpayPaymentId ? { razorpayPaymentId } : {}),
      ...(invoiceNumber ? { invoiceNumber } : {}),
      paidAt,
      ownerIds: Object.keys(ownerTotals),
      ownerTotals,
    });

    // ---- Purchases + counters ------------------------------------------------
    for (const item of order.items) {
      tx.set(userRef.collection(Collections.purchases).doc(item.designId), {
        designId: item.designId,
        orderId,
        title: item.title,
        thumbUrl: item.thumbUrl,
        fileFormat: item.fileFormat,
        pricePaid: item.price,
        purchasedAt: paidAt,
      });
      // Only existing docs: a merge-set would bring back a deleted design.
      const design = designs.get(item.designId);
      if (design?.exists) {
        tx.update(design.ref, { salesCount: FieldValue.increment(1) });
      }
    }
    if (userSnap.exists) {
      tx.update(userRef, {
        purchaseCount: FieldValue.increment(order.items.length),
      });
    }

    // Order stats are owned by the onOrderWrite trigger, not written here.

    // ---- Cart: drop what was bought, keep anything added meanwhile -----------
    if (cartSnap.exists) {
      const cartItems = (cartSnap.data() as CartDoc).items ?? [];
      const left = cartItems.filter(
        (i) => !purchasedDesignIds.includes(i.designId),
      );
      if (left.length === 0) {
        tx.delete(cartRef);
      } else if (left.length < cartItems.length) {
        tx.update(cartRef, { items: left, updatedAt: paidAt });
      }
    }

    addActivity(db, tx, {
      type: ActivityType.orderPaid,
      message: `Order ${orderId} ${isFree ? "claimed free" : "paid"} (${order.buyerName})`,
      refId: orderId,
      actorId: order.userId,
      actorName: order.buyerName,
      metadata: {
        totalAmount: order.totalAmount,
        invoiceNumber,
        itemCount: order.items.length,
      },
    });

    return {
      finalized: true,
      status: OrderStatus.paid,
      invoiceNumber,
      purchasedDesignIds,
    };
  });
}
