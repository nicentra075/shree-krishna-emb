/**
 * Pure text helpers for the admin "New purchase" alert (no Firebase imports,
 * so they are unit-testable).
 */

function text(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

/**
 * Who bought it. The profile name wins: it is the one the user set in the app.
 * The order's own buyerName comes from the Firebase Auth display name, which is
 * EMPTY for email and phone accounts. The order's buyerEmail is not used because
 * test checkout may fill it with the shop's own support address.
 */
export function buyerLabel(
  order: Record<string, unknown>,
  profile: Record<string, unknown> | undefined,
): string {
  return (
    text(profile?.name) ||
    text(order.buyerName) ||
    text(profile?.email) ||
    text(profile?.phoneNumber) ||
    "A user"
  );
}

/** Alert body. Order amounts are whole RUPEES (see createRazorpayOrder). */
export function purchaseAlertBody(
  order: Record<string, unknown>,
  buyer: string,
): string {
  const items = Array.isArray(order.items) ? order.items : [];
  const first = (items[0] ?? {}) as Record<string, unknown>;
  const design = text(first.title) || text(first.name) || "an item";
  const total = typeof order.totalAmount === "number" ? order.totalAmount : 0;
  return total > 0
    ? `${design} — ₹${total.toLocaleString("en-IN")} by ${buyer}`
    : `${design} (free) claimed by ${buyer}`;
}
