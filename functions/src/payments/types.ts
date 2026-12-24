/**
 * Shared TypeScript shapes for the payment pipeline. These mirror the JSON
 * written to Firestore (the Dart models are the cross-language contract — see
 * docs/integration/FIRESTORE_SCHEMA.md §2.5/§2.6 and core/lib/models/*).
 *
 * All money fields are integer RUPEES. Only the Razorpay API uses paise.
 */

/** Frozen item snapshot stored on the order doc (server-side, never trusted from client). */
export interface OrderItem {
  designId: string;
  title: string;
  thumbUrl: string;
  price: number; // integer rupees
  fileFormat: string;
  categoryId: string;
  categoryName: string;
}

/** Refund sub-object on a refunded/refund_initiated order. */
export interface OrderRefund {
  refundId: string;
  amount: number; // integer rupees
  reason: string;
  initiatedBy: string;
  initiatedAt: string; // ISO
  status: string; // 'refund_initiated' | 'refunded'
}

/** The `orders/{razorpayOrderId}` document shape. */
export interface OrderDoc {
  userId: string;
  buyerName: string;
  buyerEmail: string;
  items: OrderItem[];
  itemsSubtotal: number; // integer rupees
  platformFee: number; // integer rupees
  gstAmount: number; // integer rupees
  totalAmount: number; // integer rupees
  platformFeePercent: number;
  gstPercent: number;
  currency: "INR";
  /**
   * Which Razorpay account mode the order was created in. Later steps use THIS,
   * not the current setting, so switching modes never breaks open orders.
   * Absent on orders created before the field existed.
   */
  paymentMode?: "test" | "live";
  status: "created" | "paid" | "failed" | "refund_initiated" | "refunded";
  razorpayPaymentId?: string;
  invoiceNumber?: string;
  refund?: OrderRefund;
  createdAt: string; // ISO
  paidAt?: string; // ISO
  refundedAt?: string; // ISO
}

/** Item shape stored inside `carts/{uid}.items`. */
export interface CartItem {
  designId: string;
  title?: string;
  thumbUrl?: string;
  price?: number;
  categoryName?: string;
  addedAt?: string;
}

/** The `carts/{uid}` document shape. */
export interface CartDoc {
  items?: CartItem[];
  updatedAt?: string;
}
