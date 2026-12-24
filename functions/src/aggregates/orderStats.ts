/**
 * Pure rules for how an order's status change affects the stats docs (no
 * Firebase imports, so they are unit-testable). Values are added to the
 * matching fields of stats/global and statsDaily/{day}.
 */
import { OrderStatus } from "../config/constants";
import type { OrderDoc } from "../payments/types";

export interface StatsDelta {
  global: Record<string, number>;
  daily: Record<string, number>;
}

export function statsDelta(
  from: string | undefined,
  order: OrderDoc,
): StatsDelta | null {
  const to = order.status;
  // Test-key payments and free claims are not revenue.
  if (order.paymentMode === "test" || order.totalAmount <= 0) return null;

  // `failed` counts too: a failed attempt can be followed by a paid one.
  const wasUnpaid = from === OrderStatus.created || from === OrderStatus.failed;
  if (wasUnpaid && to === OrderStatus.paid) {
    return {
      global: {
        totalOrders: 1,
        totalRevenue: order.totalAmount,
        totalPlatformFees: order.platformFee,
      },
      daily: {
        ordersPaid: 1,
        revenue: order.totalAmount,
        platformFees: order.platformFee,
        gst: order.gstAmount,
      },
    };
  }

  if (from === OrderStatus.paid && to === OrderStatus.refundInitiated) {
    return { global: { pendingRefunds: 1 }, daily: {} };
  }
  // The refund failed.
  if (from === OrderStatus.refundInitiated && to === OrderStatus.paid) {
    return { global: { pendingRefunds: -1 }, daily: {} };
  }

  const wasPaid =
    from === OrderStatus.refundInitiated || from === OrderStatus.paid;
  if (wasPaid && to === OrderStatus.refunded) {
    return {
      // A refund made in the Razorpay dashboard was never pending here.
      global: from === OrderStatus.refundInitiated ? { pendingRefunds: -1 } : {},
      daily: {
        refundsCount: 1,
        refundsAmount: order.refund?.amount ?? order.totalAmount,
      },
    };
  }
  return null;
}
