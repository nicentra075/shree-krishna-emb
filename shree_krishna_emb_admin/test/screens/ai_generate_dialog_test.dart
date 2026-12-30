import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/ai_design_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/ai_garments_cubit.dart';
import 'package:shree_krishna_emb_admin/data/models/design_file_info_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_model.dart' as admin;
import 'package:shree_krishna_emb_admin/data/models/media_asset_model.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_design.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/ai_design_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/ai_garment_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/media_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/user_list_repository.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/dialogs/ai_generate_dialog.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

import '../helpers/admin_app_harness.dart' show loadAppFonts;
import 'design_edit_dialog_test.dart' as form;

const _photo =
    'https://firebasestorage.googleapis.com/v0/b/x/o/media%2F1_a.jpg?alt=media';
const _aiPhoto =
    'https://firebasestorage.googleapis.com/v0/b/x/o/media%2F1_0_ai-model-photo.jpg';
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Ai implements AiDesignRepository {
  final calls = <String>[];
  DesignFileInfo info = const DesignFileInfo(
    title: '5431-Top',
    stitchCount: 145129,
    colorCount: 1,
    heightMm: 1097,
    widthMm: 612,
    threadColors: ['Dark Green'],
    previewIsClear: true,
    suggestedName: 'Vine Border Kurti',
    suggestedDescription: 'Leafy vines rise from the hem.',
  );
  String? drawError;

  @override
  Future<Either<Failure, DesignFileInfo>> readDesignFile({
    required String filePath,
    String? photoUrl,
  }) async {
    calls.add('read $filePath ${photoUrl != null}');
    return Right(info);
  }

  @override
  Future<Either<Failure, Uint8List>> generateModelImage({
    required AiGarment garment,
    String? photoUrl,
    String? filePath,
    String notes = '',
  }) async {
    calls.add('draw ${garment.prompt} ${photoUrl != null} $notes'.trim());
    return drawError == null ? Right(_png) : Left(ServerFailure(drawError!));
  }
}

class _Media implements MediaRepository {
  int uploads = 0;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  Future<Either<Failure, MediaAssetModel>> uploadOne({
    required Uint8List bytes,
    required String filename,
    required int timestamp,
    int seed = 0,
    void Function(double progress)? onProgress,
  }) async {
    uploads++;
    return Right(
      MediaAssetModel(
        id: 'm',
        name: filename,
        url: _aiPhoto,
        path: 'media/$filename',
        createdAt: DateTime(2026),
      ),
    );
  }
}

class _Garments implements AiGarmentRepository {
  List<AiGarment> items = kBuiltInGarments;
  String? error;

  Either<Failure, List<AiGarment>> _set(List<AiGarment> next) {
    if (error != null) return Left(ServerFailure(error!));
    return Right(items = next);
  }

  @override
  Future<Either<Failure, List<AiGarment>>> list() async => _set(items);

  @override
  Future<Either<Failure, List<AiGarment>>> save(AiGarment g) async => _set(
    items.any((x) => x.id == g.id)
        ? [for (final x in items) x.id == g.id ? g : x]
        : [...items, g],
  );

  @override
  Future<Either<Failure, List<AiGarment>>> delete(String id) async =>
      _set(items.where((g) => g.id != id).toList());
}

class _Files implements DesignFileRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  Future<Either<Failure, Uint8List?>> preview(String path) async => Right(_png);
}

const _emb = DesignFileRef(
  format: 'EMB',
  name: '5431-Top.EMB',
  url: '',
  path: 'design_files/5431-Top.EMB',
);

void main() {
  late _Ai ai;
  late _Media media;
  late _Garments garments;
  AiDesignResult? result;

  setUpAll(loadAppFonts);
  setUp(() {
    ai = _Ai();
    media = _Media();
    garments = _Garments();
    GetIt.instance.registerFactory(() => AiGarmentsCubit(repository: garments));
    result = null;
    GetIt.instance.registerSingleton<DesignFileRepository>(_Files());
    GetIt.instance.registerFactory(
      () => AiDesignCubit(repository: ai, media: media),
    );
  });
  tearDown(GetIt.instance.reset);

  Future<void> open(
    WidgetTester t, {
    List<String> photos = const [],
    List<DesignFileRef> files = const [],
    bool admin = false,
    Size size = const Size(1000, 1400),
    ThemeData? theme,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showAiGenerateDialog(
                context,
                photos: photos,
                files: files,
                canManageGarments: admin,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pump(const Duration(milliseconds: 400));
  }

  // Fixed waits: the photo's loading shimmer never ends here, so
  // pumpAndSettle would time out.
  Future<void> tapOn(WidgetTester t, Finder target) async {
    await t.tap(target);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> press(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label));
    await tapOn(t, find.text(label));
  }

  // Lets snackbar timers finish.
  Future<void> settle(WidgetTester t) => t.pump(const Duration(seconds: 10));

  testWidgets('photo: nothing is saved until Use This', (t) async {
    await open(t, photos: ['https://other.site/a.jpg', _aiPhoto, _photo]);
    await press(t, 'Kurti');
    await press(t, 'Generate');
    expect(ai.calls, ['draw kurti true']);
    expect(find.textContaining('AI can change small'), findsOneWidget);
    expect(media.uploads, 0);

    await press(t, 'Try Again');
    expect(ai.calls, hasLength(2));

    await press(t, 'Use This');
    expect(media.uploads, 1);
    expect(result!.coverUrl, _aiPhoto);
    // Neither the other website nor the earlier AI photo was the source.
    expect(result!.photoUrl, _photo);
    expect(result!.info, isNull);
    await settle(t);
  });

  testWidgets('photo: cannot generate without a photo; cancel saves nothing', (
    t,
  ) async {
    await open(t);
    await press(t, 'Generate');
    expect(ai.calls, isEmpty);
    await press(t, 'Cancel');
    expect(result, isNull);
    expect(media.uploads, 0);
  });

  testWidgets('EMB: details can be edited and used without the photo', (
    t,
  ) async {
    await open(t, files: const [_emb]);
    await press(t, 'From EMB File');
    await press(t, 'Generate');
    expect(ai.calls, [
      'read design_files/5431-Top.EMB false',
      'draw saree false',
    ]);
    expect(find.text('1097 × 612 mm'), findsOneWidget);
    expect(find.text('145129'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextField, 'Vine Border Kurti').first,
      'My Name',
    );

    // Trying again only draws; the edited name stays.
    await press(t, 'Try Again');
    expect(ai.calls, hasLength(3));
    expect(find.text('My Name'), findsOneWidget);

    await press(t, 'Use this photo as the cover image');
    await press(t, 'Use This');
    expect(media.uploads, 0);
    expect(result!.coverUrl, isNull);
    expect(result!.name, 'My Name');
    expect(result!.info!.stitchCount, 145129);
    expect(result!.file, _emb);
    await settle(t);
  });

  testWidgets('EMB with a tiny preview asks for a photo, keeps the details', (
    t,
  ) async {
    ai.info = const DesignFileInfo(
      title: '5261-Top',
      stitchCount: 189970,
      aiNote: 'You have reached today\'s limit',
    );
    await open(t, files: const [_emb]);
    await press(t, 'From EMB File');
    await press(t, 'Generate');
    expect(ai.calls, hasLength(1)); // no picture was attempted
    expect(find.textContaining('too small to use'), findsOneWidget);
    expect(find.textContaining('reached today'), findsOneWidget);
    await press(t, 'Use This');
    expect(result!.name, '5261-Top');
    expect(result!.coverUrl, isNull);
    await settle(t);
  });

  testWidgets('a failed retry shows why and keeps the last photo', (t) async {
    await open(t, photos: const [_photo]);
    await press(t, 'Generate');
    ai.drawError = 'Free limit is used up';
    await press(t, 'Try Again');
    expect(find.text('Free limit is used up'), findsOneWidget);
    await press(t, 'Use This');
    expect(result!.coverUrl, _aiPhoto);
    await settle(t);
  });

  testWidgets('approved details and photo fill the design form', (t) async {
    GetIt.instance
      ..registerSingleton<AdminAuthBloc>(
        AdminAuthBloc(repository: form.fakeAuth),
      )
      ..registerSingleton<UserListRepository>(form.fakeUsers);
    final designs = await form.pumpDialog(
      t,
      settle: false,
      model: admin.DesignModel(
        id: 'd1',
        name: 'Old name',
        price: 101,
        collectionId: 'c1',
        images: const [_photo],
        designFiles: const [_emb],
        createdAt: DateTime(2026),
      ),
    );
    await press(t, 'Generate with AI');
    await press(t, 'From EMB File');
    await press(t, 'Generate');
    await press(t, 'Use This');
    await press(t, 'Save');
    final saved = designs.saved!;
    expect(saved.images, [_aiPhoto, _photo]); // model photo is the cover
    expect(saved.name, 'Vine Border Kurti');
    expect(saved.description, 'Leafy vines rise from the hem.');
    expect(saved.stitchCount, 145129);
    expect([saved.height, saved.width], [1097, 612]);
    expect(saved.colorOrNeedleCount, '1 color');
    expect(saved.designFormats, ['EMB']);
    expect(saved.designFiles, [_emb]); // not attached twice
    await settle(t);
  });

  testWidgets('the photo and the file picture open in a large view', (t) async {
    await open(t, files: const [_emb]);
    await press(t, 'From EMB File');
    await t.tap(find.byTooltip('View Larger'));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();

    await press(t, 'Generate');
    await press(t, 'View Larger');
    expect(find.text('Model Photo'), findsOneWidget);
    double scale() => t
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    await t.tap(find.byTooltip('Zoom In'));
    expect(scale(), closeTo(1.6, 0.01));
    await t.tap(find.byTooltip('Zoom Out'));
    expect(scale(), 1);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    // Looking at it neither saved nor lost the photo.
    expect(media.uploads, 0);
    expect(find.text('Use This'), findsOneWidget);
    await settle(t);
  });

  testWidgets('admin adds, edits and deletes garments', (t) async {
    await open(t, photos: const [_photo], admin: true);
    await press(t, 'Add or Edit');

    // Add: a name is needed, and it must be new.
    await press(t, 'Add Garment');
    await press(t, 'Save');
    expect(find.text('This field is required'), findsOneWidget);
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await t.enterText(fields.first, 'saree');
    await press(t, 'Save');
    expect(find.textContaining('already in the list'), findsOneWidget);
    await t.enterText(fields.first, 'Anarkali Suit');
    await t.enterText(fields.last, 'floor-length');
    await press(t, 'Save');
    expect(garments.items, hasLength(6));

    // Edit a built-in one.
    await tapOn(t, find.byTooltip('Edit').at(4));
    await t.enterText(fields.first, 'Party Gown');
    await press(t, 'Save');
    expect(garments.items[4].name, 'Party Gown');
    expect(garments.items[4].id, 'gown');

    // Delete, after a question.
    await tapOn(t, find.byTooltip('Delete').first);
    expect(find.textContaining('Delete "Saree"'), findsOneWidget);
    await tapOn(t, find.text('Cancel').last);
    expect(garments.items, hasLength(6));
    await tapOn(t, find.byTooltip('Delete').first);
    await tapOn(t, find.text('Delete').last);
    expect(garments.items.map((g) => g.name), isNot(contains('Saree')));
    await tapOn(t, find.byTooltip('Close'));

    // Saree was selected; the first one left is used instead.
    expect(find.text('Saree'), findsNothing);
    await press(t, 'Generate');
    expect(ai.calls.last, startsWith('draw kurti'));
    await press(t, 'Anarkali Suit');
    await press(t, 'Try Again');
    expect(ai.calls.last, startsWith('draw Anarkali Suit, floor-length'));
    await settle(t);
  });

  testWidgets('a garment that could not be saved keeps what was typed', (
    t,
  ) async {
    await open(t, admin: true);
    await press(t, 'Add or Edit');
    await press(t, 'Add Garment');
    garments.error = 'You do not have permission';
    await t.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .first,
      'Dupatta',
    );
    await press(t, 'Save');
    expect(find.text('You do not have permission'), findsOneWidget);
    expect(find.text('Dupatta'), findsOneWidget);
    await settle(t);
  });

  testWidgets('the last garment cannot be deleted', (t) async {
    garments.items = const [AiGarment(id: 'x', name: 'Dupatta')];
    await open(t, admin: true);
    await press(t, 'Add or Edit');
    final button = find.ancestor(
      of: find.byIcon(Icons.delete_outline),
      matching: find.byType(IconButton),
    );
    expect(t.widget<IconButton>(button).onPressed, isNull);
  });

  testWidgets('designers only choose; a failed load keeps the built-in list', (
    t,
  ) async {
    garments.error = 'offline';
    await open(t, photos: const [_photo]);
    expect(find.text('Add or Edit'), findsNothing);
    expect(find.text('Lehenga'), findsOneWidget);
  });

  for (final (width, height) in [(320.0, 640.0), (1200.0, 800.0)]) {
    testWidgets('fits ${width.toInt()}px in dark mode', (t) async {
      await open(
        t,
        files: const [_emb],
        photos: const [_photo],
        admin: true,
        size: Size(width, height),
        theme: AppTheme.darkTheme,
      );
      expect(t.takeException(), isNull);
      await press(t, 'Add or Edit');
      await press(t, 'Add Garment');
      expect(t.takeException(), isNull);
      await tapOn(t, find.text('Cancel').last);
      await tapOn(t, find.byTooltip('Close'));
      await press(t, 'From EMB File');
      await press(t, 'Generate');
      expect(t.takeException(), isNull);
      await settle(t);
    });
  }

  test('server reply is read, with missing parts left empty', () {
    final info = DesignFileInfoModel.fromFirebaseJson({
      'stitchCount': 5.0,
      'previewBase64': base64Encode(_png),
      'threadColors': ['Red'],
    });
    expect(info.stitchCount, 5);
    expect(info.preview, _png);
    expect(info.threadColors, ['Red']);
    expect(info.previewIsClear, isFalse);
    expect(info.colorText, '');
    expect(DesignFileInfoModel.fromApiJson(info.toApiJson()), info);
  });
}
