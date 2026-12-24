import assert from "node:assert/strict";
import { test } from "node:test";

import { buyerLabel, purchaseAlertBody } from "../notifications/purchaseAlert";

const order = { items: [{ title: "test design v2" }], totalAmount: 40 };

test("amount is shown in rupees, not divided by 100", () => {
  assert.equal(purchaseAlertBody(order, "Asha"), "test design v2 — ₹40 by Asha");
  assert.equal(
    purchaseAlertBody({ ...order, totalAmount: 149000 }, "Asha"),
    "test design v2 — ₹1,49,000 by Asha",
  );
});

test("free orders read as claimed", () => {
  assert.equal(
    purchaseAlertBody({ ...order, totalAmount: 0 }, "Asha"),
    "test design v2 (free) claimed by Asha",
  );
});

test("buyer is the profile name, then the best available detail", () => {
  assert.equal(buyerLabel({ buyerName: "" }, { name: "Asha" }), "Asha");
  assert.equal(buyerLabel({ buyerName: " " }, { name: "", email: "a@b.com" }), "a@b.com");
  assert.equal(buyerLabel({}, { email: "", phoneNumber: "+911" }), "+911");
  assert.equal(buyerLabel({ buyerName: "Old" }, { name: "Asha" }), "Asha");
  assert.equal(buyerLabel({ buyerName: "Nimesh" }, { name: "" }), "Nimesh");
  assert.equal(buyerLabel({ buyerName: "" }, undefined), "A user");
});
