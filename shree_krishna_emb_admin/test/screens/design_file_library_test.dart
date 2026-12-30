import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/bloc/media/design_file_library_cubit.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_design_file_datasource.dart';
import 'package:shree_krishna_emb_admin/data/models/design_file_asset_model.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/design_file_library_dialog.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

import '../helpers/admin_app_harness.dart' show loadAppFonts;

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

DesignFileAssetModel _asset(String name, String format) => DesignFileAssetModel(
  id: name,
  name: name,
  url: '',
  path: 'design_files/$name',
  format: format,
  sizeBytes: 2400000,
  createdAt: DateTime(2026),
);

class _Files implements DesignFileRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);

  @override
  Future<Either<Failure, List<DesignFileAssetModel>>> list() async => Right([
    _asset('5431-Top-with-a-long-name.EMB', 'EMB'),
    _asset('butta.DHE', 'DHE'),
    _asset('gone.EMB', 'EMB'),
  ]);

  @override
  Future<Either<Failure, Uint8List?>> preview(String path) async =>
      path.contains('gone')
      ? const Left(ServerFailure('missing'))
      : Right(path.endsWith('.EMB') ? _png : null);
}

void main() {
  setUpAll(loadAppFonts);
  setUp(
    () => GetIt.instance
      ..registerSingleton<DesignFileRepository>(_Files())
      ..registerFactory(
        () => DesignFileLibraryCubit(repository: GetIt.instance()),
      ),
  );
  tearDown(GetIt.instance.reset);

  for (final (width, theme) in [
    (320.0, AppTheme.darkTheme),
    (1200.0, AppTheme.lightTheme),
  ]) {
    testWidgets('${width.toInt()}px: see the design, then choose it', (
      t,
    ) async {
      t.view.physicalSize = Size(width, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      List<DesignFileAssetModel>? chosen;
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await showDesignFileLibrary(
                context,
                pickMode: true,
                multiSelect: true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      // Only the readable EMB has a picture; the others keep an icon.
      expect(find.byTooltip('View Larger'), findsOneWidget);
      expect(find.byIcon(Icons.insert_drive_file_outlined), findsNWidgets(2));

      // Looking at a design doesn't select it.
      await t.tap(find.byTooltip('View Larger'));
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsNothing);

      await t.tap(find.textContaining('5431-Top'));
      await t.pumpAndSettle();
      await t.tap(find.text('Use'));
      await t.pumpAndSettle();
      expect(chosen!.single.format, 'EMB');
    });
  }

  testWidgets('pictures are asked for together, once, and retried on error', (
    t,
  ) async {
    final calls = <List<String>>[];
    var fail = true;
    final loader = DesignFilePreviewLoader((paths) async {
      calls.add(paths);
      if (fail) throw StateError('offline');
      return {
        for (final p in paths) p: p == 'none' ? null : base64Encode(_png),
      };
    });
    final first = [loader.load('a'), loader.load('none')];
    for (final f in first) {
      expectLater(f, throwsA(isA<ServerException>()));
    }
    await t.pump(const Duration(milliseconds: 60));
    expect(calls, [
      ['a', 'none'],
    ]);

    fail = false;
    final again = Future.wait([loader.load('a'), loader.load('none')]);
    await t.pump(const Duration(milliseconds: 60));
    expect(await again, [_png, null]);
    expect(await loader.load('a'), _png);
    expect(calls, hasLength(2)); // remembered

    for (var i = 0; i < 60; i++) {
      loader.load('p$i');
    }
    await t.pump(const Duration(milliseconds: 60));
    expect(calls.skip(2).map((c) => c.length), [50, 10]);
  });
}
