/**
 * settleOrder — asks RAZORPAY whether an order was paid and finalizes it if so.
 *
 * Used where we cannot rely on the app or the webhook having told us: before
 * charging a buyer again, and in the scheduled reconcile job.
 */
import type Razorpay from "razorpay";
import { logger } from "firebase-functions/v2";

import { finalizeOrder } from "./finalizeOrder";
import type { OrderDoc } from "./types";

/** The parts of a Razorpay payment entity that decide whether money arrived. */
export interface PaymentLike {
  id: string;
  order_id?: string | null;
  status: string;
  amount: number | string;
  currency: string;
}

/**
 * Whether [payment] pays for [order] in full. `>=` because with customer-paid
 * fees Razorpay reports the order amount PLUS its fee.
 */
export function coversOrder(
  order: Pick<OrderDoc, "totalAmount">,
  payment: Pick<PaymentLike, "amount" | "currency">,
): boolean {
  return (
    payment.currency === "INR" &&
    Number(payment.amount) >= order.totalAmount * 100
  );
}

/**
 * Captures an `authorized` payment and returns its up-to-date version. Without
 * capture Razorpay returns the money to the buyer after a few days.
 */
export async function ensureCaptured(
  razorpay: Razorpay,
  payment: PaymentLike,
): Promise<PaymentLike> {
  if (payment.status !== "authorized") return payment;
  try {
    return await razorpay.payments.capture(
      payment.id,
      Number(payment.amount),
      payment.currency,
    );
  } catch (e: unknown) {
    // Auto-capture may have won the race: trust the current state.
    const current: PaymentLike = await razorpay.payments.fetch(payment.id);
    if (current.status === "authorized") throw e;
    return current;
  }
}

/** Returns true when the order turned out to be paid. */
export async function settleOrder(
  razorpay: Razorpay,
  orderId: string,
  order: OrderDoc,
  invoicePrefix: string,
): Promise<boolean> {
  const { items } = await razorpay.orders.fetchPayments(orderId);
  const payments = items as PaymentLike[];
  const candidate =
    payments.find((p) => p.status === "captured") ??
    payments.find((p) => p.status === "authorized");
  if (!candidate) return false;

  const payment = await ensureCaptured(razorpay, candidate);
  if (payment.status !== "captured") return false;
  if (!coversOrder(order, payment)) {
    logger.error(`Order ${orderId}: payment ${payment.id} amount mismatch`);
    return false;
  }
  await finalizeOrder(orderId, payment.id, invoicePrefix);
  return true;
}
