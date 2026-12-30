import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_core/utils/either.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart'
    show AppSnackbar;
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/categories_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/designs_cubit.dart';
import 'package:shree_krishna_emb_admin/core/utils/global_navigator.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_image_storage_datasource.dart';
import 'package:shree_krishna_emb_admin/data/models/collection_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_model.dart';
import 'package:shree_krishna_emb_admin/data/models/user_list_item_model.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/admin_auth_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/catalog_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/user_list_repository.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/dialogs/design_edit_dialog.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

class _Auth implements AdminAuthRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Storage implements ImageStorageDataSource {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Users implements UserListRepository {
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #getUsers
      ? Future.value(
          const Right<Never, List<UserListItemModel>>(<UserListItemModel>[]),
        )
      : super.noSuchMethod(i);
}

final AdminAuthRepository fakeAuth = _Auth();
final UserListRepository fakeUsers = _Users();

class _Catalog implements CatalogRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeDesignsCubit extends DesignsCubit {
  FakeDesignsCubit() : super(repository: _Catalog(), imageStorage: _Storage());
  DesignModel? saved;
  String? error;

  @override
  Future<String?> create(DesignModel design) async {
    saved = design;
    return error;
  }

  @override
  Future<String?> update(DesignModel design) => create(design);
}

class _Collections extends CollectionsCubit {
  _Collections() : super(repository: _Catalog(), imageStorage: _Storage()) {
    emit(
      CollectionsState(
        collections: [
          CollectionModel(id: 'c1', name: 'Tops', createdAt: DateTime(2026)),
        ],
      ),
    );
  }
}

DesignFileRef _file(String format, int n) =>
    DesignFileRef(format: format, name: 'part$n', url: 'u/$format/$n');

DesignModel design({
  String? collectionId = 'c1',
  List<String> formats = const ['DST', 'EMB'],
  List<DesignFileRef>? files,
}) => DesignModel(
  id: 'd1',
  name: 'Zarkhan',
  code: 'SK-104',
  price: 101,
  collectionId: collectionId,
  designFormats: formats,
  designFiles: files ?? [_file('DST', 1), _file('DST', 2), _file('EMB', 1)],
  createdAt: DateTime(2026),
);

Future<FakeDesignsCubit> pumpDialog(
  WidgetTester tester, {
  DesignModel? model,
  Size size = const Size(1400, 1300),
  ThemeData? theme,
  bool settle = true, // loading images never settle
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final designs = FakeDesignsCubit();
  AppSnackbar.setNavigatorKey(GlobalNavigator.navigatorKey); // as in main.dart
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<DesignsCubit>.value(value: designs),
        BlocProvider<CollectionsCubit>(create: (_) => _Collections()),
        BlocProvider<CategoriesCubit>(
          create: (_) =>
              CategoriesCubit(repository: _Catalog(), imageStorage: _Storage()),
        ),
      ],
      child: MaterialApp(
        navigatorKey: GlobalNavigator.navigatorKey,
        theme: theme ?? AppTheme.lightTheme,
        home: Scaffold(body: DesignEditDialog(design: model)),
      ),
    ),
  );
  settle ? await tester.pumpAndSettle() : await tester.pump();
  return designs;
}

void main() {
  setUp(() {
    GetIt.instance
      ..registerSingleton<AdminAuthBloc>(AdminAuthBloc(repository: _Auth()))
      ..registerSingleton<UserListRepository>(_Users());
  });
  tearDown(GetIt.instance.reset);

  test('codes are prefix + 6 digits and skip ones already used', () async {
    final asked = <String>[];
    final code = await allocateDesignCode(
      prefix: 'SK',
      random: Random(1),
      isTaken: (c) async {
        asked.add(c);
        return asked.length < 3;
      },
    );
    expect(code, matches(RegExp(r'^SK-\d{6}$')));
    expect(asked, hasLength(3));
    expect(code, asked.last);
  });

  test('format comes from the file extension', () {
    expect(designFormatFromName('rose.DST'), 'DST');
    expect(designFormatFromName('rose.v2.emb'), 'EMB');
    expect(designFormatFromName('rose.zip'), isNull);
    expect(designFormatFromName('rose'), isNull);
  });

  testWidgets('new design: code is automatic, not a field', (t) async {
    await pumpDialog(t);
    expect(find.text('Created automatically when you save'), findsOneWidget);
    expect(find.text('ABC-001'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('missing required fields are flagged and nothing saves', (
    t,
  ) async {
    final designs = await pumpDialog(t);
    await t.tap(find.text('Create'));
    await t.pump();
    expect(find.text('This field is required'), findsNWidgets(2));
    expect(find.text('Enter a price or turn on Free Design'), findsOneWidget);
    expect(find.text('Add at least one design file'), findsOneWidget);
    expect(designs.saved, isNull);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('a design without any file cannot be saved', (t) async {
    final designs = await pumpDialog(
      t,
      model: design(formats: const [], files: const []),
    );
    // Not flagged until the first save attempt.
    expect(find.text('Add at least one design file'), findsNothing);
    await t.tap(find.text('Save'));
    await t.pump();
    // Shown under the field and in the toast.
    expect(find.text('Add at least one design file'), findsNWidgets(2));
    expect(designs.saved, isNull);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('removing the last file of a format blocks saving until the '
      'format is turned off', (t) async {
    const error = 'Add a file for EMB, or turn that format off';
    final designs = await pumpDialog(t, model: design());
    await t.ensureVisible(find.byIcon(Icons.close).last);
    await t.tap(find.byIcon(Icons.close).last);
    await t.pump();
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text(error), findsNWidgets(2));
    expect(designs.saved, isNull);
    await t.pumpAndSettle(); // toast finishes opening, which starts its timer
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text(error), findsOneWidget); // only the one under the field

    await t.ensureVisible(find.widgetWithText(FilterChip, 'EMB'));
    await t.tap(find.widgetWithText(FilterChip, 'EMB'));
    await t.pumpAndSettle();
    expect(find.text(error), findsNothing);
    designs.error = 'offline'; // keeps the dialog open
    await t.tap(find.text('Save'));
    await t.pump();
    expect(designs.saved!.designFormats, ['DST']);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('several files per format are listed, removable and saved', (
    t,
  ) async {
    final designs = await pumpDialog(t, model: design());
    expect(find.text('SK-104'), findsOneWidget);
    expect(find.text('DST · 2 files'), findsOneWidget);
    expect(find.text('EMB · 1 file'), findsOneWidget);

    await t.ensureVisible(find.byIcon(Icons.close).first);
    await t.tap(find.byIcon(Icons.close).first);
    await t.pump();
    expect(find.text('DST · 1 file'), findsOneWidget);

    designs.error = 'offline';
    await t.tap(find.text('Save'));
    await t.pump();
    // A failed save keeps the form open.
    expect(find.byType(DesignEditDialog), findsOneWidget);
    expect(designs.saved!.code, 'SK-104');
    expect(designs.saved!.designFiles.map((f) => f.url), [
      'u/DST/2',
      'u/EMB/1',
    ]);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('turning off a format with files asks first', (t) async {
    await pumpDialog(t, model: design());
    await t.ensureVisible(find.widgetWithText(FilterChip, 'DST'));
    await t.tap(find.widgetWithText(FilterChip, 'DST'));
    await t.pumpAndSettle();
    expect(find.textContaining('removes 2 files from DST'), findsOneWidget);
    await t.tap(find.text('Cancel').last);
    await t.pumpAndSettle();
    expect(find.text('DST · 2 files'), findsOneWidget);
  });

  for (final width in [320.0, 700.0, 1400.0]) {
    testWidgets('form fits at ${width.toInt()}px in dark mode', (t) async {
      await pumpDialog(
        t,
        model: design(),
        size: Size(width, 900),
        theme: AppTheme.darkTheme,
      );
      expect(t.takeException(), isNull);
    });
  }
}
