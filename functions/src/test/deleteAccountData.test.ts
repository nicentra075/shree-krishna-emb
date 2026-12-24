import assert from "node:assert/strict";
import { test } from "node:test";

import { reviewableDesignIds } from "../users/deleteAccountData";

test("covers purchases and refunded orders without duplicates", () => {
  assert.deepEqual(
    reviewableDesignIds(
      [{ items: [{ designId: "a" }, { designId: "b" }] }, { items: [{}] }, {}],
      ["a", "c"],
    ),
    ["a", "c", "b"],
  );
});
