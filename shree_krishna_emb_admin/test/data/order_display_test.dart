import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart' show OrderModel;
import 'package:shree_krishna_emb_admin/data/datasources/firebase_orders_datasource.dart';

void main() {
  test('order number hides the test prefix but keeps the test flag', () {
    final demo = OrderModel.fromFirebaseJson(const {}, 'demo_1798094721018');
    expect(demo.displayId, '#1798094721018');
    expect(demo.isTestOrder, isTrue);
    expect(demo.id, 'demo_1798094721018');

    final live = OrderModel.fromFirebaseJson(const {}, 'order_ABC123');
    expect(live.displayId, '#order_ABC123');
    expect(live.isTestOrder, isFalse);
  });

  group('withBuyerDetails', () {
    const fill = FirebaseOrdersDataSource.withBuyerDetails;

    test('uses the profile name when the order has none', () {
      final o = fill(
        {'buyerName': '', 'buyerEmail': 'a@b.com'},
        {'name': 'Asha', 'email': 'other@b.com'},
      );
      expect(o['buyerName'], 'Asha');
      expect(o['buyerEmail'], 'a@b.com');
    });

    test('falls back to profile email, then phone', () {
      expect(fill({}, {'email': 'a@b.com'})['buyerEmail'], 'a@b.com');
      expect(
        fill({}, {'email': '', 'phoneNumber': '+911'})['buyerEmail'],
        '+911',
      );
    });

    test('keeps a saved name, and survives a missing profile', () {
      expect(
        fill({'buyerName': 'Nimesh'}, {'name': 'X'})['buyerName'],
        'Nimesh',
      );
      expect(fill({'userId': 'u1'}, null), {'userId': 'u1'});
    });
  });
}
