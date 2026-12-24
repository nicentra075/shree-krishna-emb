/**
 * deleteMyAccount — onCall. Permanently deletes the CALLER's own account.
 *
 * The uid always comes from the verified token, never from input. Admin and
 * designer accounts are refused: they own catalogue data and sales records, so
 * they must be closed by hand.
 */
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";

import { Collections, Roles } from "../config/constants";
import { auth, db } from "../lib/firebase";
import { deleteAccountData } from "./deleteAccountData";

export const deleteMyAccount = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Please sign in again and retry.");
  }

  const snap = await db.collection(Collections.users).doc(uid).get();
  const roles = [snap.data()?.role, request.auth?.token.role];
  if (roles.includes(Roles.admin) || roles.includes(Roles.designer)) {
    throw new HttpsError(
      "failed-precondition",
      "Admin and designer accounts can't be deleted in the app. " +
        "Please contact us.",
    );
  }

  try {
    await deleteAccountData(db, auth, uid);
  } catch (e) {
    logger.error(`deleteMyAccount failed for ${uid}`, e);
    throw new HttpsError("internal", "Could not delete the account.");
  }
  return { success: true };
});
