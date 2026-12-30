/**
 * Admin authorization for callable functions.
 *
 * The admin app marks admins by `users/{uid}.role == 'admin'` in Firestore
 * (this is also what firestore.rules `isAdmin()` checks). For backward
 * compatibility we ALSO accept an `admin` custom claim if one is ever set.
 * Callables should use {@link assertAdmin} instead of inlining a claim check,
 * so admin detection stays consistent across rules + functions.
 */
import { HttpsError } from "firebase-functions/v2/https";

import { Collections, Roles } from "../config/constants";
import { db } from "./firebase";

/** The subset of a callable request's `auth` that admin checks need. */
interface CallerAuth {
  uid: string;
  token: Record<string, unknown>;
}

/**
 * The caller's role: the custom claim when it is one of [accepted] (cheap),
 * otherwise the Firestore `users/{uid}.role` field, which is what the admin app
 * and the rules actually use.
 */
async function assertRole(
  auth: CallerAuth | undefined,
  accepted: string[],
  denied: string,
): Promise<string> {
  if (!auth) {
    throw new HttpsError(
      "unauthenticated",
      "You are signed out. Please sign in again and retry.",
    );
  }
  if (accepted.includes(String(auth.token.role))) return auth.uid;

  const userSnap = await db
    .collection(Collections.users)
    .doc(auth.uid)
    .get();
  if (accepted.includes(String(userSnap.data()?.role))) return auth.uid;

  throw new HttpsError("permission-denied", denied);
}

/** Throws unless the caller is a signed-in admin. Returns the caller's uid. */
export function assertAdmin(auth: CallerAuth | undefined): Promise<string> {
  return assertRole(
    auth,
    [Roles.admin],
    "Your account does not have admin access, so this action was blocked. " +
      "Ask a super-admin to set your account's role to 'admin'.",
  );
}

/** Throws unless the caller is an admin or a designer. Returns their uid. */
export function assertStaff(auth: CallerAuth | undefined): Promise<string> {
  return assertRole(
    auth,
    [Roles.admin, Roles.designer],
    "Only admins and designers can do this.",
  );
}
