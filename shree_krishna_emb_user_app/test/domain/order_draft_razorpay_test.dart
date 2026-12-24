import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_emb/domain/entities/order_draft.dart';

void main() {
  Map<String, dynamic> options({String email = '', String phone = ''}) =>
      OrderDraft.fromCart(
        items: const [],
        platformFeePercent: 0,
        gstPercent: 0,
        buyerEmail: email,
        buyerPhone: phone,
      ).razorpayContactOptions;

  test('known contact details are filled in and hidden', () {
    expect(options(email: 'a@b.com', phone: '+919876543210'), {
      'prefill': {'email': 'a@b.com', 'contact': '+919876543210'},
      'hidden': {'email': true, 'contact': true},
    });
  });

  test('phone is sent in the format Razorpay expects', () {
    for (final phone in ['9876543210', '98765 43210', '+91 98765-43210']) {
      expect(options(phone: phone)['prefill'], {'contact': '+919876543210'});
    }
    expect(options(phone: '+14155552671')['prefill'], {
      'contact': '+14155552671',
    });
  });

  test('a missing or unusable phone is still asked for', () {
    for (final phone in ['', '12345', '+91']) {
      expect(options(email: 'a@b.com', phone: phone), {
        'prefill': {'email': 'a@b.com'},
        'hidden': {'email': true},
      });
    }
    expect(options(), isEmpty);
  });
}
