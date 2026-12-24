/**
 * Payment scenarios, run against the real functions + Firestore EMULATOR with a
 * fake Razorpay. Skipped unless the emulator is running: `npm run test:payments`.
 */
import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { beforeEach, test } from "node:test";

const enabled = !!process.env.FIRESTORE_EMULATOR_HOST;
process.env.GCLOUD_PROJECT ||= "demo-payments";
process.env.RAZORPAY_KEY_SECRET = "";
process.env.RAZORPAY_KEY_SECRET_TEST = "test-secret";
process.env.RAZORPAY_KEY_SECRET_LIVE = "live-secret\n";
process.env.RAZORPAY_WEBHOOK_SECRET = "hook-secret";
process.env.SECRETS_ENCRYPTION_KEY = "enc";

/* eslint-disable @typescript-eslint/no-explicit-any */
import { db } from "../lib/firebase";
import * as rzpLib from "../lib/razorpay";
import * as payments from "../payments";
import { finalizeOrder } from "../payments/finalizeOrder";
import { reconcile } from "../payments/reconcilePayments";

// ---- Fake Razorpay ---------------------------------------------------------
type Pay = { id: string; order_id: string; status: string; amount: number; currency: string };
let pays: Record<string, Pay>;
let refunds: Record<string, any[]>;
let orderSeq = 0;
let down: boolean;
let refundError: any;
let refundCalls: number;
let modesUsed: string[];
let createdOrders: any[];

const net = () => {
  if (down) throw new TypeError("network down");
};
const fake = {
  orders: {
    create: async (o: any) => {
      net();
      createdOrders.push(o);
      return { id: `order_${++orderSeq}` };
    },
    fetchPayments: async (id: string) => {
      net();
      return { items: Object.values(pays).filter((p) => p.order_id === id) };
    },
  },
  payments: {
    fetch: async (id: string) => (net(), { ...pays[id] }),
    capture: async (id: string) => (net(), (pays[id].status = "captured"), { ...pays[id] }),
    fetchMultipleRefund: async (id: string) => (net(), { items: refunds[id] ?? [] }),
    refund: async (id: string, p: any) => {
      refundCalls++;
      if (refundError) throw refundError;
      const r = { id: `rfnd_${refundCalls}`, status: "pending", amount: p.amount };
      (refunds[id] ??= []).push(r);
      return r;
    },
  },
};
(rzpLib as any).buildRazorpayClient = async (cfg: any) => {
  modesUsed.push(cfg.paymentTestMode ? "test" : "live");
  return fake;
};

// ---- Helpers ---------------------------------------------------------------
const UID = "u1";
const call = (fn: any, data: any = {}, uid = UID, token: any = {}) =>
  fn.run({ data, auth: { uid, token } });
const order = async (id: string) => (await db.doc(`orders/${id}`).get()).data()!;
const owns = async (d: string, uid = UID) => (await db.doc(`users/${uid}/purchases/${d}`).get()).exists;
const cart = (...ids: string[]) =>
  db.doc(`carts/${UID}`).set({ items: ids.map((designId) => ({ designId, price: 100 })) });
const reason = (r: string) => (e: any) => {
  assert.equal(e.details?.reason, r, e.message);
  return true;
};
const pay = (orderId: string, id: string, status = "captured", amount = 13200) =>
  (pays[id] = { id, order_id: orderId, status, amount, currency: "INR" });
const sign = (o: string, p: string, secret = "live-secret") =>
  createHmac("sha256", secret).update(`${o}|${p}`).digest("hex");
const verify = (o: string, p: string, sig = sign(o, p)) =>
  call(payments.verifyRazorpayPayment, {
    razorpay_order_id: o, razorpay_payment_id: p, razorpay_signature: sig,
  });
const checkout = async (...ids: string[]) => {
  await cart(...ids);
  return (await call(payments.createRazorpayOrder)).razorpayOrderId as string;
};
async function hook(event: string, payload: any, secret = "hook-secret"): Promise<number> {
  const rawBody = Buffer.from(JSON.stringify({ event, payload }));
  const signature = createHmac("sha256", secret).update(rawBody).digest("hex");
  let code = 0;
  await new Promise<void>((resolve) => {
    const res: any = {
      status: (c: number) => ((code = c), res), send: () => (resolve(), res),
      on: () => res, setHeader: () => res, getHeader: () => undefined,
    };
    (payments.razorpayWebhook as any)(
      { method: "POST", headers: { "x-razorpay-signature": signature }, rawBody }, res,
    );
  });
  return code;
}
const captured = (id: string) => hook("payment.captured", { payment: { entity: pays[id] } });
const refundHook = (event: string, payId: string, amount = 13200) =>
  hook(event, { payment: { entity: pays[payId] }, refund: { entity: { id: "rfnd_x", amount, payment_id: payId } } });
const refund = (id: string) => call(payments.initiateRefund, { orderId: id, reason: "r" }, "admin", { role: "admin" });
const setMode = (paymentTestMode: boolean) => db.doc("config/platform").set({ paymentTestMode }, { merge: true });

const scenario = (name: string, fn: () => Promise<void>) => test(name, { skip: !enabled }, fn);

beforeEach(async () => {
  if (!enabled) return;
  pays = {}; refunds = {}; down = false; refundError = null; refundCalls = 0; modesUsed = []; createdOrders = [];
  await Promise.all((await db.listCollections()).map((c) => db.recursiveDelete(c)));
  await Promise.all([
    db.doc("config/platform").set({
      platformFeePercent: 12, gstPercent: 18, paymentTestMode: false,
      razorpayKeyIdTest: "rzp_test_a", razorpayKeyIdLive: "rzp_live_a", invoicePrefix: "SKE",
    }),
    db.doc(`users/${UID}`).set({ name: "Asha", email: "a@b.c", purchaseCount: 0 }),
    db.doc("designs/A").set({ status: "active", name: "A", finalPrice: 100, authorId: "d1" }),
    db.doc("designs/B").set({ status: "active", name: "B", finalPrice: 100 }),
    db.doc("designs/F").set({ status: "active", name: "F", isFree: true }),
    db.doc("designs/X").set({ status: "archived", name: "X", finalPrice: 100 }),
  ]);
});

// ---- Paying ----------------------------------------------------------------
scenario("happy path: order, verify, designs owned, cart emptied, no double finalize", async () => {
  const id = await checkout("A");
  assert.equal(createdOrders[0].amount, 13200); // ₹100 + 12% fee + 18% GST = ₹132
  assert.equal(createdOrders[0].payment_capture, true);
  pay(id, "p1");
  const r = await verify(id, "p1");
  assert.match(r.invoiceNumber, /^SKE-\d{4}-00001$/);
  assert.equal((await order(id)).buyerName, "Asha");
  assert.deepEqual((await order(id)).ownerTotals, { d1: 100 });
  assert.ok(await owns("A"));
  assert.equal((await db.doc(`carts/${UID}`).get()).exists, false);
  // Webhook + verify again, at the same time.
  await Promise.all([captured("p1"), verify(id, "p1"), hook("order.paid", { payment: { entity: pays.p1 } })]);
  assert.equal((await db.doc("designs/A").get()).get("salesCount"), 1);
  assert.equal((await db.doc(`users/${UID}`).get()).get("purchaseCount"), 1);
});

scenario("racing verify and webhook finalize exactly once", async () => {
  const id = await checkout("A");
  pay(id, "p1");
  await Promise.all([verify(id, "p1"), captured("p1"), captured("p1")]);
  assert.equal((await db.doc("designs/A").get()).get("salesCount"), 1);
});

scenario("app dies after paying: webhook alone delivers the designs", async () => {
  const id = await checkout("A");
  pay(id, "p1");
  assert.equal(await captured("p1"), 200);
  assert.ok(await owns("A"));
});

scenario("first attempt fails, second succeeds on the same order", async () => {
  const id = await checkout("A");
  await hook("payment.failed", { payment: { entity: pay(id, "p1", "failed") } });
  assert.equal((await order(id)).status, "failed");
  pay(id, "p2");
  await verify(id, "p2");
  assert.equal((await order(id)).status, "paid");
  assert.ok(await owns("A"));
  // A late failure event must not undo it.
  await hook("payment.failed", { payment: { entity: pays.p1 } });
  assert.equal((await order(id)).status, "paid");
});

scenario("wrong signature, other user's order and unknown order are refused", async () => {
  const id = await checkout("A");
  pay(id, "p1");
  await assert.rejects(verify(id, "p1", sign(id, "p1", "bad")), /signature/);
  await assert.rejects(
    call(payments.verifyRazorpayPayment, { razorpay_order_id: id, razorpay_payment_id: "p1", razorpay_signature: sign(id, "p1") }, "u2"),
    /Not your order/);
  await assert.rejects(verify("order_none", "p1"), /not found/);
  assert.equal(await owns("A"), false);
});

scenario("authorized payment is captured; underpaid or uncaptured one is refused", async () => {
  const id = await checkout("A");
  pay(id, "low", "captured", 100);
  await assert.rejects(verify(id, "low"));
  assert.equal(await captured("low"), 200);
  pay(id, "bad", "failed");
  await assert.rejects(verify(id, "bad"));
  assert.equal(await owns("A"), false);
  pay(id, "auth", "authorized");
  await verify(id, "auth");
  assert.equal(pays.auth.status, "captured");
  assert.ok(await owns("A"));
});

scenario("mode switched between paying and verifying still uses the order's keys", async () => {
  const id = await checkout("A");
  pay(id, "p1");
  await setMode(true);
  await verify(id, "p1");
  assert.ok(await owns("A"));
  await refund(id);
  assert.deepEqual([...new Set(modesUsed)], ["live"]);
});

scenario("test mode runs the same flow, with its own invoice numbers", async () => {
  await setMode(true);
  const id = await checkout("A");
  pay(id, "p1");
  const r = await verify(id, "p1", sign(id, "p1", "test-secret"));
  assert.match(r.invoiceNumber, /^TEST-SKE-/);
  assert.equal((await order(id)).paymentMode, "test");
});

// ---- Not charging twice / wrongly -------------------------------------------
scenario("paid but unconfirmed: paying again finishes the first order instead", async () => {
  const id = await checkout("A");
  pay(id, "p1");
  const again = await call(payments.createRazorpayOrder);
  assert.deepEqual(again, { completed: true, orderDocId: id });
  assert.equal(createdOrders.length, 1);
  assert.ok(await owns("A"));
});

scenario("cannot check an earlier order: does not open a new payment", async () => {
  await checkout("A");
  down = true;
  await assert.rejects(call(payments.createRazorpayOrder), reason("gateway_unavailable"));
  assert.equal(createdOrders.length, 1);
});

scenario("price change stops checkout and corrects the cart", async () => {
  await cart("A", "X");
  await db.doc("designs/A").update({ finalPrice: 200 });
  await assert.rejects(call(payments.createRazorpayOrder, { expectedTotal: 132 }), reason("price_changed"));
  assert.deepEqual((await db.doc(`carts/${UID}`).get()).get("items"), [{ designId: "A", price: 200 }]);
  assert.equal(createdOrders.length, 0);
});

scenario("empty cart, owned and unavailable designs", async () => {
  await assert.rejects(call(payments.createRazorpayOrder), reason("cart_empty"));
  await cart("X");
  await assert.rejects(call(payments.createRazorpayOrder), reason("items_unavailable"));
  await db.doc(`users/${UID}/purchases/A`).set({ designId: "A", orderId: "old" });
  await cart("A");
  await assert.rejects(call(payments.createRazorpayOrder), reason("already_owned"));
  await cart("A", "B");
  const r = await call(payments.createRazorpayOrder);
  assert.deepEqual(r.items.map((i: any) => i.designId), ["B"]);
});

scenario("wrong or missing keys stop checkout", async () => {
  await cart("A");
  await db.doc("config/platform").update({ razorpayKeyIdLive: "rzp_test_a" });
  await assert.rejects(call(payments.createRazorpayOrder), reason("not_configured"));
  await db.doc("config/platform").update({ razorpayKeyIdLive: "" });
  await assert.rejects(call(payments.createRazorpayOrder), reason("not_configured"));
});

scenario("items added to the cart while paying are kept", async () => {
  const id = await checkout("A");
  await cart("A", "B");
  pay(id, "p1");
  await captured("p1");
  assert.deepEqual((await db.doc(`carts/${UID}`).get()).get("items").map((i: any) => i.designId), ["B"]);
});

scenario("deleted design or account is not brought back by a late payment", async () => {
  const id = await checkout("A");
  await db.doc("designs/A").delete();
  await db.doc(`users/${UID}`).delete();
  pay(id, "p1");
  assert.equal(await captured("p1"), 200);
  assert.equal((await db.doc("designs/A").get()).exists, false);
  assert.equal((await db.doc(`users/${UID}`).get()).exists, false);
});

// ---- Free designs ------------------------------------------------------------
scenario("free designs: claim, mixed cart, all-free cart", async () => {
  await call(payments.claimFreeDesign, { designId: "F" });
  await call(payments.claimFreeDesign, { designId: "F" });
  assert.ok(await owns("F"));
  assert.equal((await db.collection("orders").get()).size, 1);
  assert.equal((await db.collection("counters").get()).size, 0);
  await assert.rejects(call(payments.claimFreeDesign, { designId: "A" }), /not free/);
  await db.doc(`users/${UID}/purchases/F`).delete();
  await cart("A", "F");
  assert.equal((await call(payments.createRazorpayOrder)).items.length, 2);
  await cart("F");
  assert.equal((await call(payments.createRazorpayOrder)).completed, true);
  assert.ok(await owns("F"));
});

// ---- Webhook safety ------------------------------------------------------------
scenario("webhook: bad signature refused, unknown order acknowledged, secret required", async () => {
  const id = await checkout("A");
  pay(id, "p1");
  assert.equal(await hook("payment.captured", { payment: { entity: pays.p1 } }, "bad"), 401);
  pay("order_other_shop", "p2");
  assert.equal(await captured("p2"), 200);
  process.env.RAZORPAY_WEBHOOK_SECRET = "";
  assert.equal(await hook("payment.captured", { payment: { entity: pays.p1 } }, ""), 500);
  process.env.RAZORPAY_WEBHOOK_SECRET = "hook-secret";
  assert.equal(await owns("A"), false);
});

// ---- Refunds -------------------------------------------------------------------
async function paid(...ids: string[]): Promise<string> {
  const id = await checkout(...ids);
  pay(id, `p_${id}`);
  await captured(`p_${id}`);
  return id;
}

scenario("refund: revoked at once, one refund on double click, completed by webhook", async () => {
  const id = await paid("A");
  const r = await Promise.allSettled([refund(id), refund(id)]);
  assert.equal(r.filter((x) => x.status === "fulfilled").length, 1);
  assert.equal(refundCalls, 1);
  assert.equal(await owns("A"), false);
  await refundHook("refund.created", `p_${id}`);
  assert.equal((await order(id)).status, "refund_initiated");
  await refundHook("refund.processed", `p_${id}`);
  const o = await order(id);
  assert.equal(o.status, "refunded");
  assert.equal(o.refund.reason, "r");
  assert.equal(o.refund.amount, 132);
});

scenario("refund refused by Razorpay: order stays paid with a readable reason", async () => {
  const id = await paid("A");
  refundError = { statusCode: 400, error: { description: "Your account does not have enough balance" } };
  await assert.rejects(refund(id), /enough balance/);
  assert.equal((await order(id)).status, "paid");
  assert.ok(await owns("A"));
});

scenario("refund answer lost: found at Razorpay instead of refunding twice", async () => {
  const id = await paid("A");
  refunds[`p_${id}`] = [{ id: "rfnd_lost", status: "processed", amount: 13200 }];
  refundError = new TypeError("timeout");
  await refund(id);
  assert.equal((await order(id)).status, "refunded");
  assert.equal((await order(id)).refund.refundId, "rfnd_lost");
  assert.equal(await owns("A"), false);
});

scenario("refund fails later: order paid again and designs restored", async () => {
  const id = await paid("A");
  await refund(id);
  await refundHook("refund.failed", `p_${id}`);
  assert.equal((await order(id)).status, "paid");
  assert.ok(await owns("A"));
});

scenario("dashboard refund: full one revokes, partial one does not", async () => {
  const id = await paid("A");
  await refundHook("refund.processed", `p_${id}`, 5000);
  assert.equal((await order(id)).status, "paid");
  await refundHook("refund.processed", `p_${id}`);
  assert.equal((await order(id)).status, "refunded");
  assert.equal(await owns("A"), false);
});

scenario("refunding one of two orders for a design keeps access", async () => {
  const one = await paid("A");
  await db.doc(`users/${UID}/purchases/A`).delete(); // so it can be bought again
  const two = await paid("A");
  await refund(two);
  assert.equal((await db.doc(`users/${UID}/purchases/A`).get()).get("orderId"), one);
});

// ---- Reconcile -------------------------------------------------------------------
scenario("reconcile recovers missed payments and refunds, ignores unpaid orders", async () => {
  const later = Date.now() + 15 * 60 * 1000;
  const missed = await checkout("A");
  pay(missed, "p1", "authorized");
  const abandoned = await checkout("B").catch(() => "");
  await reconcile(); // too young
  await reconcile(later);
  assert.equal((await order(missed)).status, "paid");
  if (abandoned) assert.equal((await order(abandoned)).status, "created");
  await refund(missed);
  refunds.p1[0].status = "processed";
  await reconcile(later);
  assert.equal((await order(missed)).status, "refunded");
});

scenario("reconcile undoes a refund that never reached Razorpay", async () => {
  const id = await paid("A");
  await db.doc(`orders/${id}`).update({
    status: "refund_initiated",
    refund: { refundId: "", amount: 132, initiatedAt: new Date().toISOString() },
  });
  await reconcile(Date.now() + 15 * 60 * 1000);
  assert.equal((await order(id)).status, "paid");
});

scenario("finalizing an unknown order throws", async () => {
  await assert.rejects(finalizeOrder("order_nope", "p", "SKE"), /not found/);
});
