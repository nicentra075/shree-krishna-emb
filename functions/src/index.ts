/**
 * Cloud Functions manifest for Shree Krishna Embroidery.
 *
 * Region: asia-south1 (config/constants.ts — pinned globally below).
 *
 * Phase 3 (production payments) — exported here:
 *   payments/createRazorpayOrder   (onCall)    create a Razorpay order
 *   payments/verifyRazorpayPayment (onCall)    verify signature → finalize
 *   payments/razorpayWebhook       (onRequest) idempotent source of truth
 *   payments/initiateRefund        (onCall)    admin-only refund
 *   payments/claimFreeDesign       (onCall)    get a free design (live mode)
 *   payments/reconcilePayments     (scheduled) recover missed payments/refunds
 *   aggregates/onOrderWrite        (trigger)   stats/global + statsDaily
 *   users/assignUserId             (trigger)   unique sequential userId
 *   users/onUserRoleWritten        (trigger)   mirror role -> custom claim
 *   users/deleteMyAccount          (onCall)    user deletes their own account
 *   users/refreshRoleClaim         (onCall)    self-serve claim sync + token refresh
 *
 * Paid design files — exported here:
 *   downloads/getDesignDownloadLinks (onCall)    buyer only: temporary links
 *   downloads/downloadDesignFile     (onRequest) stream a file for a link
 *   downloads/protectDesignFiles     (onCall)    admin: lock older files
 *
 * AI help for the Add Design form — exported here:
 *   ai/readDesignFile     (onCall) staff: EMB -> facts, name, description
 *   ai/generateModelImage (onCall) staff: design picture -> model photo
 *   ai/getDesignFilePreviews (onCall) staff: pictures of EMB and DST files
 *
 * Push notifications — exported here:
 *   notifications/broadcastNotification (onCall)    admin ad-hoc announcement
 *   notifications/onOrderFinalized      (trigger)   admin purchase inbox alert
 *   notifications/onDesignWritten       (trigger)   stamp activatedAt
 *   notifications/sendNewDesignDigest   (scheduled) new-design digest, <=4/day
 *
 * Deploy: see functions/RAZORPAY_SETUP.md for secrets + webhook setup.
 */
import { setGlobalOptions } from "firebase-functions/v2";

import { REGION } from "./config/constants";

setGlobalOptions({ region: REGION, maxInstances: 10 });

// ---- Payments (Phase 3) -----------------------------------------------------
export {
  createRazorpayOrder,
  claimFreeDesign,
  reconcilePayments,
  verifyRazorpayPayment,
  razorpayWebhook,
  initiateRefund,
  setRazorpaySecret,
} from "./payments";

// ---- Aggregates -------------------------------------------------------------
export { onOrderWrite } from "./aggregates/stats";

// ---- Users ------------------------------------------------------------------
export { assignUserId } from "./users/assignUserId";
export { deleteMyAccount } from "./users/deleteMyAccount";
export { onUserRoleWritten, refreshRoleClaim } from "./users/syncRoleClaim";

// ---- Paid design files ------------------------------------------------------
export {
  downloadDesignFile,
  getDesignDownloadLinks,
  protectDesignFiles,
} from "./downloads";

// ---- AI help for the Add Design form ----------------------------------------
export { generateModelImage, readDesignFile } from "./ai";
export { getDesignFilePreviews } from "./ai/filePreviews";

// ---- Reviews ----------------------------------------------------------------
export { onReviewWritten } from "./reviews/onReviewWritten";

// ---- Notifications ------------------------------------------------------------------
export { broadcastNotification } from "./notifications/broadcastNotification";
export { onOrderFinalized } from "./notifications/onOrderFinalized";
export { onDesignWritten } from "./notifications/onDesignWritten";
export { sendNewDesignDigest } from "./notifications/sendNewDesignDigest";
