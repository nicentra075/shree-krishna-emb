import 'package:shree_krishna_emb/domain/entities/order_draft.dart';

/// Why a checkout did not start or finish. The screen shows a localized message
/// for each; the technical cause is only logged.
enum CheckoutFailure {
  generic,
  network,

  /// Prices or availability changed; the server has corrected the cart.
  priceChanged,
  alreadyOwned,
  itemsUnavailable,

  /// The shop's Razorpay keys are missing or wrong.
  notConfigured,
}

/// Outcome of a checkout attempt.
///
/// - [success] true → payment captured + records written (or finalized
///   server-side); the caller should clear the cart and refresh purchases.
/// - [pending] true → the buyer PAID, but the server has not confirmed it yet.
///   Never offer to pay again: the webhook / reconcile job finishes the order.
/// - [cancelled] true → user dismissed the payment sheet; cart is untouched.
/// - [failure] non-null → no money was taken and the cart can be retried.
class CheckoutResult {
  final bool success;
  final bool pending;
  final bool cancelled;
  final String? orderId;
  final CheckoutFailure? failure;

  const CheckoutResult({
    this.success = false,
    this.pending = false,
    this.cancelled = false,
    this.orderId,
    this.failure,
  });

  factory CheckoutResult.ok({String? orderId}) =>
      CheckoutResult(success: true, orderId: orderId);

  factory CheckoutResult.awaitingConfirmation({String? orderId}) =>
      CheckoutResult(pending: true, orderId: orderId);

  factory CheckoutResult.cancel() => const CheckoutResult(cancelled: true);

  factory CheckoutResult.fail(CheckoutFailure failure) =>
      CheckoutResult(failure: failure);
}

/// Pays for a draft order. Implementations: mock (demo), test-key Razorpay,
/// and production server-trusted Razorpay. Selected at runtime by the
/// `paymentTestMode` flag.
abstract class CheckoutService {
  Future<CheckoutResult> pay(OrderDraft draft);

  /// Releases any native resources (e.g. the Razorpay instance).
  void dispose() {}
}
