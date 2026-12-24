# Razorpay Payments — Deploy & Operations (Phase 3)

Region: **asia-south1**. firebase-functions **v2**. Node 22. Design prices and order docs are
integer **RUPEES**; amounts are multiplied by 100 (paise) only when calling Razorpay.

## 1. Secrets (firebase-functions v2 `defineSecret`)

The key **secrets** are stored in Cloud Secret Manager (never in Firestore). Test vs Live is chosen
at runtime from `config/platform.paymentTestMode`.

```bash
# Razorpay key secrets — one per mode (recommended)
firebase functions:secrets:set RAZORPAY_KEY_SECRET_TEST
firebase functions:secrets:set RAZORPAY_KEY_SECRET_LIVE
# Webhook secret (the value you set when creating the webhook in Razorpay dashboard)
firebase functions:secrets:set RAZORPAY_WEBHOOK_SECRET

# Optional legacy fallback (used only if a mode-specific secret is unset)
firebase functions:secrets:set RAZORPAY_KEY_SECRET
```

## 2. Firestore config (`config/platform` — admin-write, authed-read)

The publishable **key IDs** (safe client-side) and the mode flag live in Firestore:

```jsonc
{
  "platformFeePercent": 12,        // double
  "gstPercent": 18,                // double
  "paymentTestMode": true,         // true → TEST keys, false → LIVE keys
  "razorpayKeyIdTest": "rzp_test_xxxxxxxx",
  "razorpayKeyIdLive": "rzp_live_xxxxxxxx",
  "invoicePrefix": "SKE"
  // ...other platform fields
}
```

(Legacy single `razorpayKeyId` is still honored as a fallback for either mode.)

## 3. Webhook registration (Razorpay Dashboard → Settings → Webhooks)

After deploy, the webhook URL is:

```
https://asia-south1-<PROJECT_ID>.cloudfunctions.net/razorpayWebhook
```

- Razorpay keeps Test and Live webhooks apart: register the URL **in both modes**, with the
  **same secret**, equal to `RAZORPAY_WEBHOOK_SECRET`.
- Subscribe to: `payment.captured`, `order.paid`, `payment.failed`, `refund.processed`, `refund.failed`.
- Unknown orders are answered with 200, because Razorpay disables a webhook that keeps failing.

## 4. Deploy (do NOT auto-deploy in CI without review)

```bash
cd functions
npm install
npm run build              # tsc → lib/
firebase deploy --only functions,firestore:indexes
# or target specific functions:
firebase deploy --only functions:createRazorpayOrder,functions:verifyRazorpayPayment,functions:razorpayWebhook,functions:initiateRefund,functions:onOrderWrite
```

## 5. Function contracts

| Function | Type | Auth | Input → Output |
|---|---|---|---|
| `createRazorpayOrder` | onCall | user | `{expectedTotal?}` (reads server cart) → `{razorpayOrderId, amount(paise), currency:'INR', keyId, orderDocId, breakdown, items}`, or `{completed:true, orderDocId}` when nothing is left to pay |
| `verifyRazorpayPayment` | onCall | user | `{razorpay_order_id, razorpay_payment_id, razorpay_signature}` → `{success:true, invoiceNumber, purchasedDesignIds}` |
| `claimFreeDesign` | onCall | user | `{designId}` → `{success:true, orderDocId}` |
| `razorpayWebhook` | onRequest | — (HMAC) | Razorpay event → 200 |
| `initiateRefund` | onCall | **admin** | `{orderId, reason}` → `{success:true, refundId, status}` |
| `setRazorpaySecret` | onCall | **admin** | `{mode, keyId?, secret}` → `{success:true}`; the pair is checked with Razorpay first |
| `reconcilePayments` | every 30 min | — | recovers payments and refunds whose webhook never arrived |
| `onOrderWrite` | trigger | — | `orders/{orderId}` written → maintains `stats/global` + `statsDaily/{yyyy-MM-dd}` |

## 6. Stats ownership (no double-counting)

`stats/global` and `statsDaily/*` order metrics are owned **only** by the `onOrderWrite` trigger, keyed
off status transitions (`aggregates/orderStats.ts`). Test-key orders and free claims are not counted.

## 7. Tests

```bash
npm test                 # pure logic, no emulator
npm run test:payments    # payment scenarios on the Firestore emulator (needs Java 21+)
```

## 8. Going live

1. Deploy the functions and indexes, then release the app build that goes with them.
2. In **Test mode**, save the Test Key ID + Secret in the admin panel and make one purchase, one
   declined payment, and one refund. With the secret saved, test payments use the same code as live.
3. Register the webhook in Razorpay **Live** mode (section 3).
4. Switch the admin panel to **Live** and save the Live Key ID + Secret.
5. Buy one cheap design with real money and refund it.

Do not leave a public release in Test mode: the security rules then let any signed-in user give
themselves designs.
