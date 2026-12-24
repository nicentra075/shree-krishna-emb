/**
 * Removes a user's personal data. Kept apart from the callable so it can be
 * run directly against the emulator.
 */
import type { Auth } from "firebase-admin/auth";
import type { Firestore } from "firebase-admin/firestore";

import { Collections } from "../config/constants";

/** Every design the user may have reviewed: reviews require a purchase. */
export function reviewableDesignIds(
  orders: Array<{ items?: Array<{ designId?: string }> }>,
  purchaseIds: string[],
): string[] {
  const ordered = orders.flatMap((o) =>
    (o.items ?? []).map((i) => i.designId ?? ""),
  );
  return [...new Set([...purchaseIds, ...ordered])].filter((id) => id !== "");
}

/**
 * Deletes the profile (with purchases, inbox and device tokens), cart,
 * wishlist, reviews, and finally the login. Orders are kept as financial
 * records. The login goes LAST so a failure part-way can simply be retried.
 */
export async function deleteAccountData(
  db: Firestore,
  auth: Auth,
  uid: string,
): Promise<void> {
  const userRef = db.collection(Collections.users).doc(uid);
  const [orders, purchases] = await Promise.all([
    db.collection(Collections.orders).where("userId", "==", uid).get(),
    userRef.collection(Collections.purchases).get(),
  ]);

  const designIds = reviewableDesignIds(
    orders.docs.map((d) => d.data()),
    purchases.docs.map((d) => d.id),
  );
  const reviewRefs = designIds.map((id) =>
    db
      .collection(Collections.designs)
      .doc(id)
      .collection(Collections.reviews)
      .doc(uid),
  );
  // Only existing reviews: deleting a missing one would be a wasted write.
  const reviews = reviewRefs.length > 0 ? await db.getAll(...reviewRefs) : [];
  await Promise.all(
    reviews.filter((r) => r.exists).map((r) => r.ref.delete()),
  );

  await Promise.all([
    db.collection(Collections.carts).doc(uid).delete(),
    db.collection(Collections.wishlists).doc(uid).delete(),
  ]);
  await db.recursiveDelete(userRef);

  try {
    await auth.deleteUser(uid);
  } catch (e) {
    if ((e as { code?: string }).code !== "auth/user-not-found") throw e;
  }
}
