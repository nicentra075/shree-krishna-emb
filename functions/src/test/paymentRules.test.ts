import assert from "node:assert/strict";
import { test } from "node:test";

import { statsDelta } from "../aggregates/orderStats";
import { pickKeyId, razorpayErrorMessage } from "../lib/razorpay";
import { repriceCart, toOrderItem } from "../payments/checkoutCart";
import { invoiceSequence } from "../payments/finalizeOrder";
import { coversOrder } from "../payments/settlePayment";
import type { OrderDoc } from "../payments/types";

test("a key of the wrong mode is refused", () => {
  const keys = { razorpayKeyIdTest: "rzp_test_1", razorpayKeyIdLive: "rzp_live_1" };
  assert.equal(pickKeyId(keys, true), "rzp_test_1");
  assert.equal(pickKeyId(keys, false), "rzp_live_1");
  assert.throws(() => pickKeyId({ razorpayKeyIdLive: "rzp_test_1" }, false), /rzp_live_/);
  assert.throws(() => pickKeyId({ razorpayKeyIdTest: "rzp_live_1" }, true), /rzp_test_/);
  // The mirrored key of the other mode must not be used as a fallback.
  assert.throws(() => pickKeyId({ razorpayKeyIdLive: "", razorpayKeyId: "rzp_test_1" }, false));
  assert.throws(() => pickKeyId({ razorpayKeyIdLive: " " }, false), /not set/);
});

test("Razorpay SDK errors become readable", () => {
  assert.equal(razorpayErrorMessage({ statusCode: 400, error: { description: "Low balance" } }), "Low balance");
  assert.equal(razorpayErrorMessage(new Error("timeout")), "timeout");
});

test("only active designs can be ordered; free ones cost 0", () => {
  const paid = { status: "active", name: "A", price: 200, finalPrice: 149 };
  assert.equal(toOrderItem("a", paid)?.price, 149);
  assert.equal(toOrderItem("a", { ...paid, finalPrice: undefined })?.price, 200);
  assert.equal(toOrderItem("a", { ...paid, finalPrice: 149.5 })?.price, 149);
  assert.equal(toOrderItem("a", { ...paid, isFree: true })?.price, 0);
  assert.equal(toOrderItem("a", { ...paid, status: "archived" }), null);
  assert.equal(toOrderItem("a", { ...paid, finalPrice: 0 }), null);
  assert.equal(toOrderItem("a", undefined), null);
  assert.deepEqual(
    repriceCart(
      [{ designId: "a", price: 1 }, { designId: "gone", price: 5 }],
      [toOrderItem("a", paid)!],
    ),
    [{ designId: "a", price: 149 }],
  );
});

test("payment must cover the order", () => {
  const order = { totalAmount: 199 };
  assert.ok(coversOrder(order, { amount: 19900, currency: "INR" }));
  assert.ok(coversOrder(order, { amount: 20370, currency: "INR" })); // customer pays fee
  assert.ok(!coversOrder(order, { amount: 199, currency: "INR" }));
  assert.ok(!coversOrder(order, { amount: 19900, currency: "USD" }));
});

test("test orders use their own invoice sequence", () => {
  assert.equal(invoiceSequence("SKE", 2026, false).format(42), "SKE-2026-00042");
  assert.equal(invoiceSequence("SKE", 2026, true).format(1), "TEST-SKE-2026-00001");
  assert.notEqual(
    invoiceSequence("SKE", 2026, true).counterId,
    invoiceSequence("SKE", 2026, false).counterId,
  );
});

test("stats follow every status change", () => {
  const o = (status: string, extra = {}) =>
    ({ status, totalAmount: 118, platformFee: 10, gstAmount: 8, ...extra }) as OrderDoc;
  assert.equal(statsDelta("created", o("paid"))?.daily.revenue, 118);
  assert.equal(statsDelta("failed", o("paid"))?.daily.revenue, 118);
  assert.deepEqual(statsDelta("paid", o("refund_initiated"))?.global, { pendingRefunds: 1 });
  assert.deepEqual(statsDelta("refund_initiated", o("paid")), { global: { pendingRefunds: -1 }, daily: {} });
  assert.deepEqual(statsDelta("refund_initiated", o("refunded"))?.global, { pendingRefunds: -1 });
  assert.deepEqual(statsDelta("paid", o("refunded"))?.global, {});
  assert.equal(statsDelta("created", o("failed")), null);
  assert.equal(statsDelta("created", o("paid", { paymentMode: "test" })), null);
  assert.equal(statsDelta("created", o("paid", { totalAmount: 0 })), null);
});
