import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_core/utils/either.dart';
import 'package:shree_krishna_emb_admin/bloc/transactions/orders_cubit.dart';
import 'package:shree_krishna_emb_admin/core/errors/failures.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/orders_repository.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/transactions/transactions_content_view.dart';

class _FakeRepo implements OrdersRepository {
  @override
  Future<Either<Failure, OrdersPage>> getOrders({
    required int page,
    required int pageSize,
    String? statusFilter,
    DateTime? start,
    DateTime? end,
    String? search,
    bool forceRefresh = false,
    String? ownerUid,
  }) async => const Right(OrdersPage(orders: [], totalCount: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    GetIt.instance.registerFactory<OrdersCubit>(
      () => OrdersCubit(repository: _FakeRepo()),
    );
  });
  tearDown(GetIt.instance.reset);

  for (final size in const [Size(1440, 900), Size(400, 800)]) {
    testWidgets('date range dialog hugs its fields at ${size.width}px', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: TransactionsContentView()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalization.strings.selectDateRange));
      await tester.pumpAndSettle();

      final dialog = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Material),
      );
      expect(tester.getSize(dialog.first).height, lessThan(320));
      expect(tester.takeException(), isNull);
    });
  }
}
