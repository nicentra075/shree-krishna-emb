/**
 * Turns a stored cart into priced order lines, using only server-side data.
 * No Firebase imports, so it is unit-testable.
 */
import { DesignStatus } from "../config/constants";
import type { CartItem, OrderItem } from "./types";

/**
 * Prices one design for an order, or null when it cannot be bought. Free
 * designs are priced 0. Prices are integer rupees; finalPrice already includes
 * any discount (`price` covers older docs without it).
 */
export function toOrderItem(
  id: string,
  d: Record<string, unknown> | undefined,
): OrderItem | null {
  if (!d || d.status !== DesignStatus.active) return null;

  let price = 0;
  if (d.isFree !== true) {
    const raw = d.finalPrice ?? d.price;
    if (typeof raw !== "number" || !(raw > 0)) return null;
    // The app shows whole rupees (it drops decimals), so charge the same.
    price = Math.trunc(raw);
    if (price <= 0) return null;
  }

  const images = d.images as string[] | undefined;
  const formats = d.designFormats as string[] | undefined;
  return {
    designId: id,
    title: (d.name as string | undefined) ?? "",
    thumbUrl: images && images.length > 0 ? images[0] : "",
    price,
    fileFormat:
      formats && formats.length > 0
        ? formats.join("/")
        : ((d.designFormat as string | undefined) ?? ""),
    categoryId: (d.categoryId as string | undefined) ?? "",
    categoryName: (d.categoryName as string | undefined) ?? "",
  };
}

/** The buyer's cart with current prices, minus anything not in the order. */
export function repriceCart(
  cartItems: CartItem[],
  orderItems: OrderItem[],
): CartItem[] {
  const byId = new Map(orderItems.map((i) => [i.designId, i]));
  return cartItems
    .filter((i) => byId.has(i.designId))
    .map((i) => ({ ...i, price: byId.get(i.designId)!.price }));
}
