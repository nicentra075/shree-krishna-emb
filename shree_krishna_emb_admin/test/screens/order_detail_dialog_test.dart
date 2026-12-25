import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart'
    show OrderModel, OrderRefundModel, OrderStatus;
import 'package:shree_krishna_emb_admin/bloc/transactions/orders_cubit.dart';
import 'package:shree_krishna_emb_admin/screens/transactions/order_detail_dialog.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

import '../helpers/admin_app_harness.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(registerFakeAdminServices);
  tearDown(GetIt.instance.reset);

  final createdAt = DateTime.utc(2026, 3, 14, 5);

  OrderModel order(
    OrderStatus status, {
    String id = 'order_1',
    int total = 500,
    String? paymentId,
    String? invoice,
    OrderRefundModel? refund,
  }) => OrderModel(
    id: id,
    userId: 'u1',
    buyerName: 'Asha',
    buyerEmail: 'asha@example.com',
    itemsSubtotal: total,
    platformFee: 0,
    gstAmount: 0,
    totalAmount: total,
    status: status,
    razorpayPaymentId: paymentId,
    invoiceNumber: invoice,
    refund: refund,
    createdAt: createdAt,
  );

  Future<void> open(WidgetTester t, OrderModel o) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: BlocProvider<OrdersCubit>(
          create: (_) => GetIt.instance<OrdersCubit>(),
          child: Scaffold(body: OrderDetailDialog(order: o)),
        ),
      ),
    );
    await settle(t);
    expect(t.takeException(), isNull);
  }

  testWidgets('a paid order shows and copies its ids, and can be refunded', (
    t,
  ) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await open(
      t,
      order(OrderStatus.paid, paymentId: 'pay_1', invoice: 'SKE-2026-00001'),
    );
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('pay_1'), findsOneWidget);
    expect(find.text('SKE-2026-00001'), findsOneWidget);
    expect(find.text('Refund'), findsOneWidget);
    // Stored in UTC, shown in the device's time zone.
    expect(
      find.text(DateFormat('dd MMM yyyy, hh:mm a').format(createdAt.toLocal())),
      findsOneWidget,
    );
    await t.tap(find.byIcon(Icons.copy_outlined).first);
    await t.pump();
    expect(copied, 'pay_1');
    await t.pump(const Duration(seconds: 10));
  });

  for (final (name, o, reason) in [
    ('unpaid', order(OrderStatus.created), 'Not paid yet'),
    ('failed', order(OrderStatus.failed), 'Payment failed'),
    ('free', order(OrderStatus.paid, total: 0), 'Free order'),
    ('demo', order(OrderStatus.paid, id: 'demo_1'), 'None for demo orders'),
    ('blank', order(OrderStatus.paid, paymentId: ''), 'Not recorded'),
  ]) {
    testWidgets('$name order says why ids are missing, no refund', (t) async {
      await open(t, o);
      expect(find.text(reason), findsNWidgets(2));
      expect(find.text('Refund'), findsNothing);
    });
  }

  testWidgets('a refunded order shows its refund id', (t) async {
    await open(
      t,
      order(
        OrderStatus.refunded,
        paymentId: 'pay_1',
        invoice: 'SKE-2026-00001',
        refund: const OrderRefundModel(refundId: 'rfnd_1', amount: 500),
      ),
    );
    expect(find.text('rfnd_1'), findsOneWidget);
    expect(find.text('Refund'), findsNothing);
  });
}
