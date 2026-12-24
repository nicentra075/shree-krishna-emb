import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/data/services/invoice_pdf_service.dart';
import 'package:shree_krishna_emb/data/services/server_razorpay_checkout.dart';
import 'package:shree_krishna_emb/domain/entities/order_draft.dart';
import 'package:shree_krishna_emb/domain/services/checkout_service.dart';
import 'package:shree_krishna_emb/screens/purchases/orders_tab.dart';

/// Answers `open` with whatever the test wants the payment sheet to report.
class _FakeRazorpay implements Razorpay {
  _FakeRazorpay(this.onOpen);

  final void Function(_FakeRazorpay) onOpen;
  final handlers = <String, Function>{};
  Map<String, dynamic>? options;

  void success(String orderId) => handlers[Razorpay.EVENT_PAYMENT_SUCCESS]!(
    PaymentSuccessResponse('pay_1', orderId, 'sig', null),
  );
  void error(int code) => handlers[Razorpay.EVENT_PAYMENT_ERROR]!(
    PaymentFailureResponse(code, 'x', null),
  );

  @override
  void on(String event, Function handler) => handlers[event] = handler;

  // Like the plugin: fails outside the caller's reach.
  @override
  void open(Map<String, dynamic> options) async {
    this.options = options;
    await Future<void>.value();
    onOpen(this);
  }

  @override
  void clear() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FirebaseFunctionsException _error(String code, [String? reason]) =>
    // ignore: invalid_use_of_protected_member
    FirebaseFunctionsException(
      code: code,
      message: code,
      details: reason == null ? null : {'reason': reason},
    );

void main() {
  const draft = OrderDraft(
    items: [],
    subtotal: 100,
    platformFee: 12,
    gst: 20,
    total: 132,
    platformFeePercent: 12,
    gstPercent: 18,
  );
  const order = {
    'razorpayOrderId': 'order_1',
    'amount': 13200,
    'currency': 'INR',
    'keyId': 'rzp_live_a',
    'orderDocId': 'order_1',
  };

  late _FakeRazorpay sheet;
  late List<(String, Map<String, dynamic>)> calls;

  Future<CheckoutResult> pay({
    Object create = order,
    List<Object> verify = const [
      {'success': true},
    ],
    required void Function(_FakeRazorpay) onOpen,
  }) {
    sheet = _FakeRazorpay(onOpen);
    calls = [];
    final answers = [...verify];
    return ServerRazorpayCheckout(
      businessName: 'Shop',
      createRazorpay: () => sheet,
      verifyRetryDelays: const [Duration.zero, Duration.zero],
      callFunction: (name, data) async {
        calls.add((name, data));
        final answer = name == CloudFunctionNames.createRazorpayOrder
            ? create
            : answers.removeAt(0);
        if (answer is Map) return Map<String, dynamic>.from(answer);
        throw answer;
      },
    ).pay(draft).timeout(const Duration(seconds: 5));
  }

  test('pays the server amount and confirms', () async {
    final r = await pay(onOpen: (s) => s.success('order_1'));
    expect(r.success, isTrue);
    expect(r.orderId, 'order_1');
    expect(calls.first.$2, {'expectedTotal': 132});
    expect(sheet.options!['amount'], 13200);
    expect(sheet.options!['order_id'], 'order_1');
  });

  test('a lost connection while confirming is retried', () async {
    final r = await pay(
      verify: [
        _error('unavailable'),
        _error('internal'),
        {'success': true},
      ],
      onOpen: (s) => s.success('order_1'),
    );
    expect(r.success, isTrue);
  });

  test('paid but never confirmed is pending, not failed', () async {
    for (final verify in [
      List<Object>.filled(3, _error('unavailable')),
      <Object>[_error('failed-precondition')],
      <Object>[
        {'success': false},
      ],
    ]) {
      final r = await pay(verify: verify, onOpen: (s) => s.success('order_1'));
      expect(r.pending, isTrue);
      expect(r.failure, isNull);
    }
  });

  test('cancelled, no network, declined', () async {
    final cancelled = await pay(
      onOpen: (s) => s.error(Razorpay.PAYMENT_CANCELLED),
    );
    expect(cancelled.cancelled, isTrue);
    final offline = await pay(onOpen: (s) => s.error(Razorpay.NETWORK_ERROR));
    expect(offline.failure, CheckoutFailure.network);
    final declined = await pay(onOpen: (s) => s.error(Razorpay.UNKNOWN_ERROR));
    expect(declined.failure, CheckoutFailure.generic);
  });

  test('a payment sheet that cannot open does not hang', () async {
    final r = await pay(
      onOpen: (_) => throw PlatformException(code: 'no_activity'),
    );
    expect(r.failure, CheckoutFailure.generic);
  });

  test('a late result of an earlier payment does not end this one', () async {
    final r = await pay(
      verify: [
        {'success': true},
        {'success': true},
      ],
      onOpen: (s) async {
        s.success('order_old');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        s.error(Razorpay.PAYMENT_CANCELLED);
      },
    );
    expect(r.cancelled, isTrue);
    expect(calls.last.$2['razorpay_order_id'], 'order_old');
  });

  test('server refusals map to their own message; sheet stays shut', () async {
    const reasons = {
      'price_changed': CheckoutFailure.priceChanged,
      'already_owned': CheckoutFailure.alreadyOwned,
      'items_unavailable': CheckoutFailure.itemsUnavailable,
      'not_configured': CheckoutFailure.notConfigured,
    };
    for (final MapEntry(key: reason, value: failure) in reasons.entries) {
      final r = await pay(
        create: _error('failed-precondition', reason),
        onOpen: (_) => fail('sheet opened'),
      );
      expect(r.failure, failure);
    }
    final down = await pay(
      create: _error('unavailable', 'gateway_unavailable'),
      onOpen: (_) => fail('sheet opened'),
    );
    expect(down.failure, CheckoutFailure.network);
  });

  test('nothing left to pay succeeds without a payment sheet', () async {
    final r = await pay(
      create: {'completed': true, 'orderDocId': 'order_0'},
      onOpen: (_) => fail('sheet opened'),
    );
    expect(r.success, isTrue);
    expect(r.orderId, 'order_0');
  });

  test('order amounts are rupees, for live orders too', () {
    expect(orderAmountInr(199), '₹199');
    expect(InvoicePdfService.formatAmount(199), 'Rs. 199.00');
  });

  test('server orders paid with a test key are marked as test', () {
    OrderModel make(Map<String, dynamic> json) =>
        OrderModel.fromFirebaseJson(json, 'order_1');
    expect(make({'paymentMode': 'test'}).isTestOrder, isTrue);
    expect(make({'paymentMode': 'test'}).displayId, '#order_1');
    expect(make({'paymentMode': 'live'}).isTestOrder, isFalse);
  });
}
