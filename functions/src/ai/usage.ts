/** Daily per-person limits, so one person can't use up the free allowance. */
import type { Firestore } from "firebase-admin/firestore";
import { HttpsError } from "firebase-functions/v2/https";

import { Collections } from "../config/constants";

export const DAILY_LIMITS = { image: 20, text: 40 } as const;
export type UsageKind = keyof typeof DAILY_LIMITS;

export interface DailyUsage {
  day: string;
  image: number;
  text: number;
}

/** Today's counts, starting again at zero each UTC day like the allowance. */
export function usageToday(
  saved: Partial<DailyUsage> | undefined,
  day: string,
): DailyUsage {
  return saved?.day === day
    ? { day, image: saved.image ?? 0, text: saved.text ?? 0 }
    : { day, image: 0, text: 0 };
}

async function change(
  db: Firestore,
  uid: string,
  kind: UsageKind,
  by: 1 | -1,
): Promise<void> {
  const ref = db.collection(Collections.aiUsage).doc(uid);
  await db.runTransaction(async (tx) => {
    const day = new Date().toISOString().slice(0, 10);
    const usage = usageToday((await tx.get(ref)).data(), day);
    if (by === 1 && usage[kind] >= DAILY_LIMITS[kind]) {
      throw new HttpsError(
        "resource-exhausted",
        `You have reached today's limit of ${DAILY_LIMITS[kind]} AI ` +
          `${kind === "image" ? "pictures" : "file reads"}. ` +
          "It resets at 5:30 AM India time.",
      );
    }
    usage[kind] = Math.max(0, usage[kind] + by);
    tx.set(ref, usage);
  });
}

/** Counts one use, and gives it back if [work] fails. */
export async function withDailyLimit<T>(
  db: Firestore,
  uid: string,
  kind: UsageKind,
  work: () => Promise<T>,
): Promise<T> {
  await change(db, uid, kind, 1);
  try {
    return await work();
  } catch (e) {
    await change(db, uid, kind, -1).catch(() => undefined);
    throw e;
  }
}
