/**
 * Refund state changes shared by the initiateRefund callable, the webhook and
 * the reconcile job. All are idempotent.
 *
 *   paid → refund_initiated → refunded
 *   paid → refunded            (refund made in the Razorpay dashboard)
 *   refund_initiated → paid    (refund failed; access is given back)
 */
import type Razorpay from "razorpay";

import { ActivityType, Collections, OrderStatus } from "../config/constants";
import { db } from "../lib/firebase";
import { addActivity } from "../utils/activity";
import { nowIso } from "../utils/dates";
import type { OrderDoc } from "./types";

const orders = () => db.collection(Collections.orders);

function purchaseRef(uid: string, designId: string) {
  return db
    .collection(Collections.users)
    .doc(uid)
    .collection(Collections.purchases)
    .doc(designId);
}

/**
 * Removes access to the refunded order's designs, except designs the buyer also
 * paid for in another order: those are re-pointed to that order.
 */
export async function revokePurchases(
  orderId: string,
  order: OrderDoc,
): Promise<void> {
  const mine = await orders().where("userId", "==", order.userId).get();
  const otherOwner = new Map<string, string>();
  for (const doc of mine.docs) {
    const other = doc.data() as OrderDoc;
    if (doc.id === orderId || other.status !== OrderStatus.paid) continue;
    for (const item of other.items) otherOwner.set(item.designId, doc.id);
  }

  await db.runTransaction(async (tx) => {
    const refs = order.items.map((i) => purchaseRef(order.userId, i.designId));
    if (refs.length === 0) return;
    const snaps = await tx.getAll(...refs);
    for (const snap of snaps) {
      // Owned through another order already: this refund doesn't touch it.
      if (!snap.exists || snap.get("orderId") !== orderId) continue;
      const other = otherOwner.get(snap.id);
      if (other) {
        tx.update(snap.ref, { orderId: other });
      } else {
        tx.delete(snap.ref);
      }
    }
  });
}

/** Marks an order refunded. `amountPaise` is what Razorpay sent back. */
export async function completeRefund(
  orderId: string,
  refund: { id: string; amountPaise: number },
): Promise<void> {
  const ref = orders().doc(orderId);
  const refundedAt = nowIso();

  const order = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const o = snap.data() as OrderDoc;
    if (
      o.status !== OrderStatus.refundInitiated &&
      o.status !== OrderStatus.paid
    ) {
      return null;
    }
    tx.update(ref, {
      status: OrderStatus.refunded,
      refundedAt,
      refund: {
        reason: "Refunded in the Razorpay dashboard",
        initiatedBy: "razorpay",
        initiatedAt: refundedAt,
        // Keep the admin's own details when the refund started in our panel.
        ...(o.status === OrderStatus.refundInitiated ? o.refund : {}),
        refundId: refund.id,
        amount: Math.round(refund.amountPaise / 100),
        status: OrderStatus.refunded,
      },
    });
    addActivity(db, tx, {
      type: ActivityType.refundCompleted,
      message: `Refund completed for order ${orderId}`,
      refId: orderId,
      actorId: o.userId,
      actorName: o.buyerName,
      metadata: { amount: Math.round(refund.amountPaise / 100) },
    });
    return o;
  });
  if (order) await revokePurchases(orderId, order);
}

/** The refund did not go through: back to `paid`, with the designs restored. */
export async function revertRefund(orderId: string): Promise<void> {
  const ref = orders().doc(orderId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const o = snap.data() as OrderDoc;
    if (o.status !== OrderStatus.refundInitiated) return;
    tx.update(ref, { status: OrderStatus.paid, "refund.status": "failed" });
    for (const item of o.items) {
      tx.set(purchaseRef(o.userId, item.designId), {
        designId: item.designId,
        orderId,
        title: item.title,
        thumbUrl: item.thumbUrl,
        fileFormat: item.fileFormat,
        pricePaid: item.price,
        purchasedAt: o.paidAt ?? nowIso(),
      });
    }
  });
}

/** The refund Razorpay holds for a payment, or null when there is none. */
export async function findRefund(
  razorpay: Razorpay,
  paymentId: string,
): Promise<{ id: string; status: string; amountPaise: number } | null> {
  const { items } = await razorpay.payments.fetchMultipleRefund(paymentId, {});
  const found = items.find((r) => r.status !== "failed") ?? items[0];
  if (!found) return null;
  return {
    id: found.id,
    status: found.status,
    amountPaise: Number(found.amount ?? 0),
  };
}

/** Brings a `refund_initiated` order in line with what Razorpay says. */
export async function settleRefund(
  razorpay: Razorpay,
  orderId: string,
  order: OrderDoc,
): Promise<void> {
  if (!order.razorpayPaymentId) return;
  const refund = await findRefund(razorpay, order.razorpayPaymentId);
  if (!refund || refund.status === "failed") {
    await revertRefund(orderId);
  } else if (refund.status === "processed") {
    await completeRefund(orderId, refund);
  } else {
    // Still pending at the bank: make sure our side of it is complete.
    await orders().doc(orderId).update({ "refund.refundId": refund.id });
    await revokePurchases(orderId, order);
  }
}
