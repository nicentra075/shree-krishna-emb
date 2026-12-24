/**
 * onOrderWrite — onDocumentWritten('orders/{orderId}') stats aggregator.
 *
 * SINGLE OWNER of order-derived aggregates so they can never be double-counted.
 * It reacts to STATUS TRANSITIONS (before.status → after.status) and applies
 * the matching delta (see orderStats.ts) to stats/global and
 * statsDaily/{yyyy-MM-dd}. The payment functions only change `status` once per
 * real transition and are themselves idempotent.
 *
 * All money is integer RUPEES, like the order docs.
 */
import { FieldValue } from "firebase-admin/firestore";
import { onDocumentWritten } from "firebase-functions/v2/firestore";

import { Collections, Docs } from "../config/constants";
import { db } from "../lib/firebase";
import type { OrderDoc } from "../payments/types";
import { nowIso, todayKey } from "../utils/dates";
import { statsDelta } from "./orderStats";

function increments(values: Record<string, number>) {
  return Object.fromEntries(
    Object.entries(values).map(([k, v]) => [k, FieldValue.increment(v)]),
  );
}

export const onOrderWrite = onDocumentWritten(
  `${Collections.orders}/{orderId}`,
  async (event) => {
    const before = event.data?.before.data() as OrderDoc | undefined;
    const after = event.data?.after.data() as OrderDoc | undefined;

    // Ignore deletes and writes with no real status change.
    if (!after || before?.status === after.status) return;
    const delta = statsDelta(before?.status, after);
    if (!delta) return;

    const batch = db.batch();
    if (Object.keys(delta.global).length > 0) {
      batch.set(
        db.collection(Collections.stats).doc(Docs.statsGlobal),
        { ...increments(delta.global), updatedAt: nowIso() },
        { merge: true },
      );
    }
    if (Object.keys(delta.daily).length > 0) {
      const day = todayKey();
      batch.set(
        db.collection(Collections.statsDaily).doc(day),
        { date: day, ...increments(delta.daily) },
        { merge: true },
      );
    }
    await batch.commit();
  },
);
