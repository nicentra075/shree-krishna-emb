/**
 * createRazorpayOrder — onCall, auth required.
 *
 * Input:  { expectedTotal?: number }  the rupee total the buyer was shown
 * Output: { razorpayOrderId, amount (paise), currency, keyId, orderDocId, ... }
 *     or  { completed: true, orderDocId } when there is nothing left to pay
 *
 * Flow (docs/integration/FIRESTORE_SCHEMA.md §8 Purchase):
 *   1. If an earlier order for these designs was in fact paid (app closed,
 *      network lost, webhook missed), finish THAT one instead of charging twice.
 *   2. Price the cart from designs/{id} — NEVER from client prices. Designs
 *      that are inactive or already owned are left out.
 *   3. Compute fee + GST (utils/money.ts). Money is integer rupees.
 *   4. If the total differs from what the buyer saw, correct their cart and
 *      stop: nobody is charged an amount they were not shown.
 *   5. Create the Razorpay order (paise) and write orders/{razorpayOrderId}.
 *
 * Errors carry `details.reason` so the app can show a localized message.
 */
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";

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
import { nowIso } from "../utils/dates";
import { computeOrderAmounts } from "../utils/money";
import { repriceCart, toOrderItem } from "./checkoutCart";
import { finalizeOrder } from "./finalizeOrder";
import { settleOrder } from "./settlePayment";
import type { CartDoc, OrderDoc, OrderItem } from "./types";

/** Unfinished orders older than this are left to the reconcile job. */
const RECENT_ORDER_MS = 24 * 60 * 60 * 1000;
const MAX_RECENT_ORDERS = 5;

async function readCart(uid: string): Promise<CartDoc> {
  const snap = await db.collection(Collections.carts).doc(uid).get();
  return (snap.data() as CartDoc | undefined) ?? {};
}

export const createRazorpayOrder = onCall(
  {
    secrets: [
      RAZORPAY_KEY_SECRET,
      RAZORPAY_KEY_SECRET_TEST,
      RAZORPAY_KEY_SECRET_LIVE,
      SECRETS_ENCRYPTION_KEY,
    ],
  },
  async (request) => {
    const auth = request.auth;
    if (!auth) {
      throw new HttpsError("unauthenticated", "Sign in required.");
    }
    const uid = auth.uid;
    const { expectedTotal } = (request.data ?? {}) as {
      expectedTotal?: number;
    };

    let cart = await readCart(uid);
    if (!cart.items?.length) {
      throw new HttpsError("failed-precondition", "Your cart is empty.", {
        reason: "cart_empty",
      });
    }

    let platform;
    let razorpay;
    try {
      platform = await loadPlatformConfig();
      razorpay = await buildRazorpayClient(platform);
    } catch (e: unknown) {
      logger.error("createRazorpayOrder: payments are not configured", e);
      throw new HttpsError(
        "failed-precondition",
        "Payments are not set up correctly. Please contact support.",
        { reason: "not_configured" },
      );
    }
    const paymentMode = platform.paymentTestMode ? "test" : "live";

    // ---- 1. Was an earlier attempt already paid? ---------------------------
    const cartIds = new Set(cart.items.map((i) => i.designId));
    const unfinished = await db
      .collection(Collections.orders)
      .where("userId", "==", uid)
      .where("status", "in", [OrderStatus.created, OrderStatus.failed])
      .get();
    const recent = unfinished.docs
      .map((d) => ({ id: d.id, order: d.data() as OrderDoc }))
      .filter(
        ({ order }) =>
          (order.paymentMode ?? paymentMode) === paymentMode &&
          Date.now() - Date.parse(order.createdAt) < RECENT_ORDER_MS &&
          order.items.some((i) => cartIds.has(i.designId)),
      )
      .sort((a, b) => b.order.createdAt.localeCompare(a.order.createdAt))
      .slice(0, MAX_RECENT_ORDERS);
    let settledOrderId = "";
    for (const { id, order } of recent) {
      try {
        if (await settleOrder(razorpay, id, order, platform.invoicePrefix)) {
          settledOrderId = id;
        }
      } catch (e: unknown) {
        // Unknown whether that order was paid, so charging again is not safe.
        logger.error(`createRazorpayOrder: could not check order ${id}`, e);
        throw new HttpsError(
          "unavailable",
          "Could not reach the payment service. Please try again.",
          { reason: "gateway_unavailable" },
        );
      }
    }
    if (settledOrderId) {
      cart = await readCart(uid); // finalizeOrder removed what was bought
      if (!cart.items?.length) {
        return { completed: true, orderDocId: settledOrderId };
      }
    }

    // ---- 2. Price the cart server-side --------------------------------------
    const cartItems = cart.items ?? [];
    // De-dupe designIds (digital goods: one purchase per design).
    const designIds = [...new Set(cartItems.map((i) => i.designId))].filter(
      (id) => id,
    );
    const userRef = db.collection(Collections.users).doc(uid);
    const [userSnap, ...snaps] = await db.getAll(
      userRef,
      ...designIds.map((id) => db.collection(Collections.designs).doc(id)),
      ...designIds.map((id) =>
        userRef.collection(Collections.purchases).doc(id),
      ),
    );
    const designSnaps = snaps.slice(0, designIds.length);
    const owned = new Set(
      snaps
        .slice(designIds.length)
        .filter((s) => s.exists)
        .map((s) => s.id),
    );
    const items = designSnaps
      .filter((s) => !owned.has(s.id))
      .map((s) => toOrderItem(s.id, s.data()))
      .filter((i): i is OrderItem => i !== null);

    // ---- 3. Amounts (integer rupees) ----------------------------------------
    const amounts = computeOrderAmounts(
      items.reduce((sum, i) => sum + i.price, 0),
      platform.platformFeePercent,
      platform.gstPercent,
    );

    // ---- 4. Never charge something else than what was shown -----------------
    const changed =
      typeof expectedTotal === "number" &&
      expectedTotal !== amounts.totalAmount;
    if (items.length === 0 || changed) {
      await db
        .collection(Collections.carts)
        .doc(uid)
        .set({ items: repriceCart(cartItems, items), updatedAt: nowIso() });
      if (items.length > 0) {
        throw new HttpsError(
          "failed-precondition",
          "Prices or availability changed. Please review your cart.",
          { reason: "price_changed", total: amounts.totalAmount },
        );
      }
      if (settledOrderId || owned.size === designIds.length) {
        throw new HttpsError(
          "failed-precondition",
          "You already own these designs.",
          { reason: "already_owned" },
        );
      }
      throw new HttpsError(
        "failed-precondition",
        "These designs are no longer available.",
        { reason: "items_unavailable" },
      );
    }

    // ---- 5. Create the order ------------------------------------------------
    const profile = userSnap.data() ?? {};
    const orderDoc: OrderDoc = {
      userId: uid,
      // Email and phone accounts have no name in their token.
      buyerName:
        (auth.token.name as string | undefined) ||
        (profile.name as string | undefined) ||
        "",
      buyerEmail:
        (auth.token.email as string | undefined) ||
        (profile.email as string | undefined) ||
        "",
      items,
      itemsSubtotal: amounts.itemsSubtotal,
      platformFee: amounts.platformFee,
      gstAmount: amounts.gstAmount,
      totalAmount: amounts.totalAmount,
      platformFeePercent: platform.platformFeePercent,
      gstPercent: platform.gstPercent,
      currency: "INR",
      paymentMode,
      status: OrderStatus.created,
      createdAt: nowIso(),
    };

    // Every design in the cart is free: no payment needed.
    if (amounts.totalAmount <= 0) {
      const ref = db
        .collection(Collections.orders)
        .doc(`free_${db.collection(Collections.orders).doc().id}`);
      await ref.set(orderDoc);
      await finalizeOrder(ref.id, "", platform.invoicePrefix);
      return { completed: true, orderDocId: ref.id };
    }

    const amountPaise = amounts.totalAmount * 100;
    let razorpayOrderId: string;
    try {
      const rzpOrder = await razorpay.orders.create({
        amount: amountPaise,
        currency: "INR",
        receipt: `sk_${uid.slice(0, 12)}_${Date.now()}`,
        // Without capture Razorpay returns the money; don't depend on the
        // dashboard's own capture setting.
        payment_capture: true,
        notes: { uid, itemCount: String(items.length) },
      });
      razorpayOrderId = rzpOrder.id;
    } catch (e: unknown) {
      logger.error(
        `createRazorpayOrder: Razorpay refused: ${razorpayErrorMessage(e)}`,
      );
      throw new HttpsError(
        "unavailable",
        "Could not start the payment. Please try again.",
        { reason: "gateway_unavailable" },
      );
    }
    await db.collection(Collections.orders).doc(razorpayOrderId).set(orderDoc);

    // Publishable keyId only — the secret stays server-side.
    return {
      razorpayOrderId,
      amount: amountPaise,
      currency: "INR",
      keyId: platform.keyId,
      orderDocId: razorpayOrderId,
      breakdown: amounts,
      items,
    };
  },
);
