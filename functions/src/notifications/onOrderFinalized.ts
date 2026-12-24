/**
 * onOrderFinalized — writes one admin_notifications doc when an order
 * transitions into 'paid'. Admin-only inbox item; no FCM push.
 */
import { onDocumentWritten } from "firebase-functions/v2/firestore";

import { Collections, Docs, NotificationType, OrderStatus } from "../config/constants";
import { db } from "../lib/firebase";
import { buyerLabel, purchaseAlertBody } from "./purchaseAlert";

export const onOrderFinalized = onDocumentWritten(`${Collections.orders}/{orderId}`, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!after) return;
  // refund_initiated → paid is a failed refund, not a new purchase.
  const becamePaid =
    before?.status !== OrderStatus.paid &&
    before?.status !== OrderStatus.refundInitiated &&
    after.status === OrderStatus.paid;
  if (!becamePaid) return;

  const settings = await db.collection(Collections.config).doc(Docs.configNotifications).get();
  if (settings.exists && settings.get("purchaseAlertsEnabled") === false) return;

  const items: Array<Record<string, unknown>> = Array.isArray(after.items) ? after.items : [];
  const first = items[0] ?? {};
  const userId = typeof after.userId === "string" ? after.userId : "";
  const profile = userId
    ? (await db.collection(Collections.users).doc(userId).get()).data()
    : undefined;
  const body = purchaseAlertBody(after, buyerLabel(after, profile));

  await db.collection(Collections.adminNotifications).add({
    type: NotificationType.purchase,
    title: "New purchase",
    body,
    data: {
      orderId: event.params.orderId,
      designId: (first.designId as string) ?? "",
      userId,
    },
    readBy: [],
    createdAt: new Date().toISOString(),
  });
});
