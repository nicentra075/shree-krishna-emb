/**
 * claimFreeDesign — onCall, auth required.
 *
 * Input:  { designId }
 * Output: { success: true, orderDocId }
 *
 * Gives the caller a free design. In LIVE mode the security rules stop the app
 * from writing purchases itself, so this is the only way to get one there.
 * Claiming a design that is already owned succeeds without a second order.
 */
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { Collections, OrderStatus } from "../config/constants";
import { db } from "../lib/firebase";
import { loadInvoicePrefix } from "../lib/razorpay";
import { nowIso } from "../utils/dates";
import { toOrderItem } from "./checkoutCart";
import { finalizeOrder } from "./finalizeOrder";
import type { OrderDoc } from "./types";

export const claimFreeDesign = onCall(async (request) => {
  const auth = request.auth;
  if (!auth) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }
  const { designId } = (request.data ?? {}) as { designId?: unknown };
  if (
    typeof designId !== "string" ||
    designId.length === 0 ||
    designId.includes("/")
  ) {
    throw new HttpsError("invalid-argument", "designId is required.");
  }

  const userRef = db.collection(Collections.users).doc(auth.uid);
  const [userSnap, ownedSnap, designSnap] = await db.getAll(
    userRef,
    userRef.collection(Collections.purchases).doc(designId),
    db.collection(Collections.designs).doc(designId),
  );
  if (ownedSnap.exists) {
    return { success: true, orderDocId: ownedSnap.get("orderId") ?? "" };
  }
  const item = toOrderItem(designId, designSnap.data());
  if (!item || item.price > 0) {
    throw new HttpsError("failed-precondition", "This design is not free.", {
      reason: "items_unavailable",
    });
  }

  const profile = userSnap.data() ?? {};
  const order: OrderDoc = {
    userId: auth.uid,
    buyerName:
      (auth.token.name as string | undefined) ||
      (profile.name as string | undefined) ||
      "",
    buyerEmail:
      (auth.token.email as string | undefined) ||
      (profile.email as string | undefined) ||
      "",
    items: [item],
    itemsSubtotal: 0,
    platformFee: 0,
    gstAmount: 0,
    totalAmount: 0,
    platformFeePercent: 0,
    gstPercent: 0,
    currency: "INR",
    status: OrderStatus.created,
    createdAt: nowIso(),
  };
  const orders = db.collection(Collections.orders);
  const ref = orders.doc(`free_${orders.doc().id}`);
  await ref.set(order);
  await finalizeOrder(ref.id, "", await loadInvoicePrefix());
  return { success: true, orderDocId: ref.id };
});
