import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/core/utils/app_logger.dart';
import 'package:shree_krishna_emb/domain/entities/order_draft.dart';
import 'package:shree_krishna_emb/domain/services/checkout_service.dart';

/// Calls a Cloud Function by name. Replaced in tests.
typedef CallFunction =
    Future<Map<String, dynamic>> Function(
      String name,
      Map<String, dynamic> data,
    );

/// Server-trusted Razorpay checkout, used for LIVE payments and for test-key
/// payments once the test secret is saved.
///
/// Flow:
///  1. `createRazorpayOrder` → server re-reads the cart, computes authoritative
///     amounts, creates the Razorpay order, writes `orders/{razorpayOrderId}`
///     (status created), and returns the order id + key + amount (paise).
///  2. Open the Razorpay sheet with that server `order_id`.
///  3. On success → `verifyRazorpayPayment` → server verifies the signature,
///     finalizes the order (status paid), writes purchases, clears the cart.
///
/// The client never writes orders/purchases here — the functions do, gated by
/// Firestore rules.
///
/// Once Razorpay reports success the buyer HAS paid, so whatever goes wrong
/// after that is reported as awaiting confirmation, never as a failure.
class ServerRazorpayCheckout implements CheckoutService {
  final String _businessName;
  final CallFunction _call;
  final Razorpay Function() _createRazorpay;

  /// Waits before each further attempt to confirm a payment.
  final List<Duration> _verifyRetryDelays;

  Razorpay? _razorpay;
  Completer<CheckoutResult>? _completer;
  String? _orderId;

  ServerRazorpayCheckout({
    required String businessName,
    CallFunction? callFunction,
    Razorpay Function()? createRazorpay,
    List<Duration> verifyRetryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 4),
    ],
  }) : _businessName = businessName,
       _call = callFunction ?? _callFirebase,
       _createRazorpay = createRazorpay ?? Razorpay.new,
       _verifyRetryDelays = verifyRetryDelays;

  static Future<Map<String, dynamic>> _callFirebase(
    String name,
    Map<String, dynamic> data,
  ) async {
    final result = await FirebaseFunctions.instanceFor(
      region: CloudFunctionNames.region,
    ).httpsCallable(name).call<Map<String, dynamic>>(data);
    return Map<String, dynamic>.from(result.data as Map);
  }

  @override
  Future<CheckoutResult> pay(OrderDraft draft) async {
    // 1. Ask the server to create the Razorpay order.
    final Map<String, dynamic> created;
    try {
      created = await _call(
        CloudFunctionNames.createRazorpayOrder,
        <String, dynamic>{'expectedTotal': draft.total},
      );
    } on FirebaseFunctionsException catch (e) {
      AppLogger.logError('createRazorpayOrder failed: ${e.code} ${e.message}');
      return CheckoutResult.fail(_failureFor(e));
    } catch (e, s) {
      AppLogger.logError('createRazorpayOrder error', error: e, stackTrace: s);
      return CheckoutResult.fail(CheckoutFailure.generic);
    }

    // Nothing left to pay: an earlier payment had gone through after all, or
    // every design in the cart is free.
    if (created['completed'] == true) {
      return CheckoutResult.ok(orderId: created['orderDocId'] as String?);
    }

    final razorpayOrderId = created['razorpayOrderId'] as String?;
    final keyId = created['keyId'] as String?;
    final amountPaise = (created['amount'] as num?)?.toInt();
    final currency = created['currency'] as String? ?? 'INR';

    if (razorpayOrderId == null ||
        razorpayOrderId.isEmpty ||
        keyId == null ||
        keyId.isEmpty ||
        amountPaise == null) {
      AppLogger.logError('createRazorpayOrder returned an invalid response');
      return CheckoutResult.fail(CheckoutFailure.generic);
    }
    _orderId = razorpayOrderId;

    // 2. Open the native Razorpay sheet bound to the server order.
    final completer = Completer<CheckoutResult>();
    _completer = completer;

    // The plugin's open() is fire-and-forget: without this zone a platform
    // error would be lost and the screen would stay on its loader forever.
    runZonedGuarded(
      () {
        final razorpay = _createRazorpay();
        _razorpay = razorpay;
        razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
        razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
        razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
        razorpay.open(<String, dynamic>{
          'key': keyId,
          'amount': amountPaise,
          'currency': currency,
          'order_id': razorpayOrderId,
          'name': _businessName.isEmpty ? 'Shree Krishna' : _businessName,
          'description': 'Design purchase',
          // Already known from the account, so the sheet needn't ask.
          ...draft.razorpayContactOptions,
        });
      },
      (e, s) {
        AppLogger.logError('Razorpay open failed', error: e, stackTrace: s);
        _settle(CheckoutResult.fail(CheckoutFailure.generic));
      },
    );

    return completer.future;
  }

  Future<void> _onSuccess(PaymentSuccessResponse response) async {
    // 3. Verify server-side; the function finalizes the order + purchases.
    final verified = await _verify(response);

    // The plugin can first deliver the result of an EARLIER payment that Android
    // interrupted. That one is now confirmed; the current sheet is still open.
    final orderId = response.orderId;
    if (orderId != null && orderId.isNotEmpty && orderId != _orderId) return;

    _settle(
      verified
          ? CheckoutResult.ok(orderId: _orderId)
          : CheckoutResult.awaitingConfirmation(orderId: _orderId),
    );
  }

  /// Confirms the payment, retrying while the server can't be reached. Returns
  /// false when it is still unconfirmed; the server then finishes it by itself.
  Future<bool> _verify(PaymentSuccessResponse response) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final data = await _call(
          CloudFunctionNames.verifyRazorpayPayment,
          <String, dynamic>{
            'razorpay_order_id': response.orderId,
            'razorpay_payment_id': response.paymentId,
            'razorpay_signature': response.signature,
          },
        );
        return data['success'] == true;
      } on FirebaseFunctionsException catch (e) {
        AppLogger.logError(
          'verifyRazorpayPayment failed: ${e.code} ${e.message}',
        );
        if (!_retryable.contains(e.code)) return false;
      } catch (e, s) {
        AppLogger.logError(
          'verifyRazorpayPayment error',
          error: e,
          stackTrace: s,
        );
      }
      if (attempt >= _verifyRetryDelays.length) return false;
      await Future<void>.delayed(_verifyRetryDelays[attempt]);
    }
  }

  static const _retryable = {
    'unavailable',
    'deadline-exceeded',
    'internal',
    'unknown',
    'aborted',
  };

  static CheckoutFailure _failureFor(FirebaseFunctionsException e) {
    final details = e.details;
    switch (details is Map ? details['reason'] : null) {
      case 'price_changed':
        return CheckoutFailure.priceChanged;
      case 'already_owned':
        return CheckoutFailure.alreadyOwned;
      case 'items_unavailable' || 'cart_empty':
        return CheckoutFailure.itemsUnavailable;
      case 'not_configured':
        return CheckoutFailure.notConfigured;
    }
    return e.code == 'unavailable' || e.code == 'deadline-exceeded'
        ? CheckoutFailure.network
        : CheckoutFailure.generic;
  }

  void _onError(PaymentFailureResponse response) {
    if (response.code == Razorpay.PAYMENT_CANCELLED) {
      _settle(CheckoutResult.cancel());
      return;
    }
    AppLogger.logError(
      'Razorpay payment error: ${response.code} ${response.message}',
    );
    _settle(
      CheckoutResult.fail(
        response.code == Razorpay.NETWORK_ERROR
            ? CheckoutFailure.network
            : CheckoutFailure.generic,
      ),
    );
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    _settle(CheckoutResult.cancel());
  }

  void _settle(CheckoutResult result) {
    _razorpay?.clear();
    final completer = _completer;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  @override
  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
  }
}
