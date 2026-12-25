import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shree_krishna_core/errors/failures.dart' as core;
import 'package:shree_krishna_core/models/platform_settings_model.dart';
import 'package:shree_krishna_core/utils/either.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart'
    show AppTextField;
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/categories_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/designs_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/media/media_manager_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/platform_config/platform_config_cubit.dart';
import 'package:shree_krishna_emb_admin/core/constants/app_constants.dart';
import 'package:shree_krishna_emb_admin/core/errors/failures.dart' as admin;
import 'package:shree_krishna_emb_admin/data/datasources/firebase_image_storage_datasource.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_platform_config_datasource.dart';
import 'package:shree_krishna_emb_admin/data/models/category_model.dart';
import 'package:shree_krishna_emb_admin/data/models/collection_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_file_asset_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_model.dart';
import 'package:shree_krishna_emb_admin/data/models/home_feed_config_model.dart';
import 'package:shree_krishna_emb_admin/data/models/media_asset_model.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';
import 'package:shree_krishna_emb_admin/domain/entities/media_item.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/admin_auth_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/catalog_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/home_config_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/media_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/platform_config_repository.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/designs_view.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/catalog_scaffold.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/image_picker_field.dart';
import 'package:shree_krishna_emb_admin/screens/media/media_content_view.dart';
import 'package:shree_krishna_emb_admin/screens/settings/widgets/design_zoom_section.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

import '../helpers/admin_app_harness.dart' show loadAppFonts;

const _base = 'https://firebasestorage.googleapis.com/v0/b/x/o';
final _day = DateTime(2026);

DesignModel _design(
  String code, {
  List<String> images = const [],
  List<DesignFileRef> files = const [],
}) => DesignModel(
  id: code,
  name: 'Design $code',
  code: code,
  price: 10,
  images: images,
  designFormats: {for (final f in files) f.format}.toList(),
  designFiles: files,
  createdAt: _day,
);

DesignFileRef _ref(String format) => DesignFileRef(
  format: format,
  name: 'a.$format',
  url: '',
  path: 'f/$format',
);

class _Media implements MediaRepository {
  final deleted = <String>[];
  bool refuse = false;
  @override
  Future<Either<Never, List<MediaAssetModel>>> list() async => Right([
    for (final n in ['used', 'banner', 'free'])
      MediaAssetModel(
        id: n,
        name: '$n.png',
        url: '$_base/media%2F$n.png?token=lib',
        path: 'media/$n.png',
        createdAt: _day,
      ),
  ]);
  @override
  Future<Either<core.Failure, void>> delete(MediaAssetModel asset) async {
    if (refuse) return const Left(core.ServerFailure('denied'));
    deleted.add(asset.id);
    return const Right(null);
  }

  @override
  Future<Either<Never, void>> deleteStored({
    String url = '',
    String path = '',
  }) async {
    deleted.add(path.isEmpty ? url : path);
    return const Right(null);
  }

  @override
  Future<Either<Never, Uint8List>> download({
    String url = '',
    String path = '',
  }) async => Right(Uint8List(1));
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Files implements DesignFileRepository {
  @override
  Future<Either<Never, List<DesignFileAssetModel>>> list() async =>
      const Right([]);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Home implements HomeConfigRepository {
  @override
  Future<Either<Never, HomeFeedConfig>> read() async =>
      const Right(HomeFeedConfig());
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Catalog implements CatalogRepository {
  final detached = <(String, String)>[];
  bool failDesigns = false;
  List<DesignModel> designs = [
    _design(
      'SK-1',
      images: [
        '$_base/media%2Fused.png?token=other',
        'https://x.test/loose.png',
      ],
      files: [_ref('DST'), _ref('EMB')],
    ),
  ];
  @override
  dynamic noSuchMethod(Invocation i) => switch (i.memberName) {
    #getDesigns => Future<Either<admin.Failure, List<DesignModel>>>.value(
      failDesigns ? const Left(admin.ServerFailure('x')) : Right(designs),
    ),
    #getCollections =>
      Future<Either<admin.Failure, List<CollectionModel>>>.value(
        Right([
          CollectionModel(
            id: 'c',
            name: 'Tops',
            imageUrl: '$_base/media%2Fbanner.png?token=z',
            createdAt: _day,
          ),
        ]),
      ),
    #getCategories => Future<Either<admin.Failure, List<CategoryModel>>>.value(
      const Right([]),
    ),
    #removeMediaFromDesign => _detach(i),
    _ => super.noSuchMethod(i),
  };
  Future<Either<admin.Failure, void>> _detach(Invocation i) async {
    detached.add((
      i.positionalArguments[0] as String,
      i.positionalArguments[1] as String,
    ));
    return const Right(null);
  }
}

class _Storage implements ImageStorageDataSource {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth implements AdminAuthRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Config implements PlatformConfigRepository {
  bool? saved;
  bool fail = false;
  @override
  Future<Either<admin.Failure, PlatformConfig>> getConfig() async =>
      const Right(PlatformConfig(settings: PlatformSettingsModel()));
  @override
  Future<Either<admin.Failure, void>> setZoomBeforePurchase({
    required bool enabled,
    required String updatedBy,
  }) async {
    if (fail) return const Left(admin.ServerFailure('offline'));
    saved = enabled;
    return const Right(null);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Designs extends DesignsCubit {
  _Designs(List<DesignModel> designs)
    : super(repository: _Catalog(), imageStorage: _Storage()) {
    emit(DesignsState(status: CatalogStatus.loaded, designs: designs));
  }
}

void _size(WidgetTester t, double width) {
  t.view.physicalSize = Size(width, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _Media media;
  late _Catalog catalog;
  late _Config config;
  MediaManagerCubit cubit() => MediaManagerCubit(
    media: media,
    files: _Files(),
    catalog: catalog,
    home: _Home(),
  );
  MediaItem item(MediaManagerCubit c, String part) =>
      c.state.items.firstWhere((i) => i.key.contains(part));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    media = _Media();
    catalog = _Catalog();
    config = _Config();
    GetIt.instance
      ..registerSingleton<AdminAuthBloc>(AdminAuthBloc(repository: _Auth()))
      ..registerFactory<MediaManagerCubit>(cubit)
      ..registerFactory<PlatformConfigCubit>(
        () => PlatformConfigCubit(repository: config),
      );
  });
  tearDown(GetIt.instance.reset);

  test('uses are matched even when the link token differs', () async {
    final c = cubit();
    await c.load();
    expect(item(c, 'used.png').designCodes, ['SK-1']);
    expect(item(c, 'banner.png').otherUses.single.name, 'Tops');
    expect(item(c, 'free.png').isUsed, isFalse);
    // Files only a design refers to are listed too.
    expect(item(c, 'loose.png').designCodes, ['SK-1']);
    expect(item(c, 'f/DST').kind, MediaKind.designFile);
  });

  test('a load that misses data is an error, not "unused"', () async {
    catalog.failDesigns = true;
    final c = cubit();
    await c.load();
    expect(c.state.status, CatalogStatus.error);
    expect(c.state.items, isEmpty);
  });

  test('delete removes the file and detaches it from designs', () async {
    final c = cubit();
    await c.load();
    expect(await c.remove(item(c, 'used.png')), MediaDeleteResult.deleted);
    expect(catalog.detached, [('SK-1', 'media/used.png')]);
    expect(media.deleted, ['used']);
    expect(c.state.busy, isEmpty);
  });

  test('nothing is deleted when in use elsewhere, changed or failed', () async {
    final c = cubit();
    await c.load();
    expect(
      await c.remove(item(c, 'banner.png')),
      MediaDeleteResult.usesChanged,
    );
    final free = item(c, 'free.png');
    catalog.designs = [
      ...catalog.designs,
      _design('SK-2', images: ['$_base/media%2Ffree.png?token=n']),
    ];
    expect(await c.remove(free), MediaDeleteResult.usesChanged);
    media.refuse = true;
    expect(await c.remove(item(c, 'used.png')), MediaDeleteResult.failed);
    expect(media.deleted, isEmpty);
    expect(catalog.detached, isEmpty);
  });

  test('removing a file drops its format only when it was the last', () {
    final update = _design(
      'A',
      files: [_ref('DST'), _ref('EMB')],
    ).updateWithoutMedia('f/DST');
    expect(update['designFormats'], ['EMB']);
    expect(update['designFiles'], hasLength(1));
    expect(update.containsKey('images'), isFalse);
    expect(_design('A').updateWithoutMedia('nope'), isEmpty);
  });

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('design images can be reordered (${platform.name})', (t) async {
      var urls = ['a', 'b', 'c'];
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, setState) => AppMultiImagePicker(
                label: 'x',
                values: urls,
                folder: 'f',
                onChanged: (v) => setState(() => urls = v),
              ),
            ),
          ),
        ),
      );
      Future<void> drag(int from, int to) async {
        final g = await t.startGesture(
          t.getCenter(find.byKey(ValueKey('design-image-$from'))),
          kind: platform == TargetPlatform.android
              ? PointerDeviceKind.touch
              : PointerDeviceKind.mouse,
        );
        await t.pump(const Duration(milliseconds: 700));
        final target = t.getCenter(find.byKey(ValueKey('design-image-$to')));
        await g.moveTo(target + const Offset(5, 5));
        await t.pump();
        await g.moveTo(target);
        await t.pump();
        await g.up();
        await t.pump();
      }

      await drag(2, 0);
      expect(urls, ['c', 'a', 'b']);
      await drag(0, 1);
      expect(urls, ['a', 'c', 'b']);
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('designs switch to a grid and the choice is remembered', (
    t,
  ) async {
    _size(t, 1400);
    await t.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<DesignsCubit>(
            create: (_) => _Designs([_design('SK-1')]),
          ),
          BlocProvider(
            create: (_) =>
                CollectionsCubit(repository: catalog, imageStorage: _Storage()),
          ),
          BlocProvider(
            create: (_) =>
                CategoriesCubit(repository: catalog, imageStorage: _Storage()),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: DesignsView())),
      ),
    );
    await _settle(t);
    expect(find.byType(CatalogListRow), findsOneWidget);
    await t.tap(find.byIcon(Icons.grid_view_outlined));
    await _settle(t);
    expect(find.byType(CatalogGridCard), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.kDesignsGridView), isTrue);
  });

  testWidgets('deleting from the Media page asks first', (t) async {
    _size(t, 1400);
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: MediaContentView())),
    );
    await _settle(t);
    await t.tap(find.text('Design Files'));
    await _settle(t);
    expect(find.text('SK-1'), findsNWidgets(2));
    await t.tap(find.byIcon(Icons.delete_outline).first);
    await _settle(t);
    expect(
      find.textContaining('no longer be able to download'),
      findsOneWidget,
    );
    expect(media.deleted, isEmpty);
    await t.tap(find.widgetWithText(FilledButton, 'Delete'));
    await _settle(t);
    expect(media.deleted, hasLength(1));
    expect(find.text('SK-1'), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
  });

  for (final width in [320.0, 700.0, 1400.0]) {
    testWidgets('Media page and preview fit at ${width.toInt()}px, dark', (
      t,
    ) async {
      _size(t, width);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: MediaContentView()),
        ),
      );
      await _settle(t);
      expect(t.takeException(), isNull);
      await t.tap(find.text('Design Files'));
      await _settle(t);
      await t.tap(find.text('SK-1').first);
      await _settle(t);
      expect(find.textContaining('Used in'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  for (final width in [320.0, 393.0, 599.0, 648.0, 1400.0]) {
    testWidgets('page buttons fit at ${width.toInt()}px', (t) async {
      await t.runAsync(loadAppFonts);
      _size(t, width);
      final pages = <int>[];
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CatalogScaffold(
              status: CatalogStatus.loaded,
              isEmpty: false,
              emptyText: '',
              onRetry: () {},
              itemCount: 1,
              itemBuilder: (_, _) => const SizedBox(),
              currentPage: 120,
              totalPages: 240,
              onPageChanged: pages.add,
              onPageSizeChanged: (_) {},
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      await t.tap(find.byIcon(Icons.chevron_left));
      await t.tap(find.byIcon(Icons.chevron_right));
      expect(pages, [119, 121]);
    });
  }

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets('Media filters on a phone, ${theme.brightness.name}', (
      t,
    ) async {
      _size(t, 393);
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: MediaContentView()),
        ),
      );
      await _settle(t);
      // Kind switch fills the row; search and "Not used" share the next one.
      expect(t.getSize(find.byType(SegmentedButton<MediaKind>)).width, 361);
      expect(
        t.getCenter(find.byType(AppTextField)).dy,
        moreOrLessEquals(t.getCenter(find.byType(FilterChip)).dy, epsilon: 1),
      );

      await t.enterText(find.byType(AppTextField), 'zzz');
      await t.tap(find.byType(FilterChip));
      await _settle(t);
      final label = find.descendant(
        of: find.byType(FilterChip),
        matching: find.byType(RichText),
      );
      final text = t.widget<RichText>(label.first).text.style!.color!;
      final fill = theme.chipTheme.selectedColor!;
      final (a, b) = (text.computeLuminance(), fill.computeLuminance());
      final contrast = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
      expect(contrast, greaterThan(4.5));

      // Turning to a wide layout keeps what was typed.
      _size(t, 1000);
      await _settle(t);
      expect(find.text('zzz'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('zoom switch saves, and stays put when saving fails', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: DesignZoomSection())),
    );
    await _settle(t);
    bool on() => t.widget<Switch>(find.byType(Switch)).value;
    expect(on(), isFalse);
    config.fail = true;
    await t.tap(find.byType(Switch));
    await _settle(t);
    expect(on(), isFalse);
    config.fail = false;
    await t.tap(find.byType(Switch));
    await _settle(t);
    expect(on(), isTrue);
    expect(config.saved, isTrue);
    await t.pump(const Duration(seconds: 10));
  });
}
