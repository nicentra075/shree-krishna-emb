import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/data/services/invoice_pdf_service.dart';
import 'package:shree_krishna_emb/screens/purchases/order_detail_screen.dart';
import 'package:shree_krishna_emb/screens/support/about_us_screen.dart';
import 'package:shree_krishna_emb/screens/support/contact_us_screen.dart';
import 'package:shree_krishna_emb/widgets/legal_consent_text.dart';

OrderModel _order(int gst) => OrderModel.fromFirebaseJson({
  'userId': 'u1',
  'gstAmount': gst,
  'gstPercent': gst > 0 ? 18 : 0,
  'createdAt': '2026-12-24T00:00:00.000Z',
}, 'demo_1');

void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: child));
  }

  test('GST appears on the invoice only when it was charged', () {
    expect(InvoicePdfService.titleFor(_order(0)), 'INVOICE');
    expect(InvoicePdfService.hasGst(_order(0)), isFalse);
    expect(InvoicePdfService.titleFor(_order(7)), 'TAX INVOICE');
    expect(InvoicePdfService.hasGst(_order(7)), isTrue);
  });

  testWidgets('order screen shows clean ids, never the demo prefix', (t) async {
    final order = OrderModel.fromFirebaseJson({
      'userId': 'u1',
      'status': 'paid',
      'razorpayPaymentId': 'pay_ABC',
      'createdAt': '2026-12-24T00:00:00.000Z',
    }, 'demo_1798107387294');
    expect(InvoicePdfService.fileNameFor(order), 'invoice_1798107387294.pdf');

    await pump(t, OrderDetailScreen(order: order));
    expect(find.text('Order ID: #1798107387294'), findsOneWidget);
    expect(find.text('Transaction ID: pay_ABC'), findsOneWidget);
    expect(find.textContaining('demo_'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('contact screen offers WhatsApp and email at 320px', (t) async {
    await pump(t, const ContactUsScreen());
    expect(find.text('WhatsApp Support'), findsOneWidget);
    expect(find.text(BrandConfig.current.supportEmail), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('about screen shows the business details at 320px', (t) async {
    await pump(t, const AboutUsScreen());
    // The app name in the heading can match the business name.
    expect(find.text(BrandConfig.current.businessName), findsWidgets);
    expect(find.text(BrandConfig.current.businessAddress), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('consent line names both documents at 320px', (t) async {
    await pump(t, const Scaffold(body: LegalConsentText()));
    expect(
      find.text(
        'By continuing, you agree to our Terms & Conditions and '
        'Privacy Policy.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });
}
