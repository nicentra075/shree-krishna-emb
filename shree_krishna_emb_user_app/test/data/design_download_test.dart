import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_core/errors/failures.dart';
import 'package:shree_krishna_core/utils/either.dart';
import 'package:shree_krishna_emb/bloc/design_download/design_download_cubit.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_catalog_query_datasource.dart';
import 'package:shree_krishna_emb/data/repositories/design_files_repository_impl.dart';
import 'package:shree_krishna_emb/data/services/android_download_engine.dart';
import 'package:shree_krishna_emb/data/services/in_app_download_engine.dart';
import 'package:shree_krishna_emb/data/services/notification_service.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';
import 'package:shree_krishna_emb/domain/repositories/design_files_repository.dart';
import 'package:shree_krishna_emb/domain/services/design_download_engine.dart';
import 'package:shree_krishna_emb/screens/catalog/widgets/design_downloads_section.dart';

class _Repo implements DesignFilesRepository {
  Failure? failure;

  @override
  Future<Either<Failure, List<DesignFileLink>>> getLinks(String id) async =>
      failure != null
      ? Left(failure!)
      : const Right([
          DesignFileLink(index: 0, format: 'DST', name: 'rose.dst', url: 'a'),
          DesignFileLink(index: 2, format: 'DST', name: 'Rose.dst', url: 'b'),
          DesignFileLink(index: 3, format: 'EMB', name: 'rose', url: 'c'),
        ]);
}

class _Engine implements DesignDownloadEngine {
  bool allowed = true;
  DesignDownloadJob? job;
  DesignDownload? now;
  String? opened;

  @override
  Future<bool> start(DesignDownloadJob j) async {
    if (allowed) job = j;
    return allowed;
  }

  @override
  Future<DesignDownload?> status() async => now;

  @override
  Future<bool> openFolder(String folder) async {
    opened = folder;
    return true;
  }
}

const _design = DesignDetail(
  id: 'd1',
  name: 'Zarkhan/Top: 01',
  code: 'SK-482913',
  images: [],
  price: 101,
  discountAmount: 0,
  isFree: false,
  finalPrice: 101,
  stitchCount: 0,
  height: 0,
  width: 0,
  designFormats: ['DST', 'EMB'],
  designFiles: [
    DesignFileDownload(index: 0, format: 'DST', name: 'rose.dst'),
    DesignFileDownload(index: 2, format: 'DST', name: 'Rose.dst'),
    DesignFileDownload(index: 3, format: 'EMB', name: 'rose'),
  ],
);

const _folder = 'Shree Krishna Embroidery/Zarkhan Top 01 (SK-482913)';
const _done = DesignDownload(
  status: DesignDownloadStatus.done,
  designId: 'd1',
  fraction: 1,
  folder: _folder,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Repo repo;
  late _Engine engine;

  setUp(() {
    repo = _Repo();
    engine = _Engine();
  });

  DesignDownloadCubit cubit() => DesignDownloadCubit(
    repository: repo,
    engine: engine,
    pollEvery: const Duration(milliseconds: 5),
  );

  test('sends every file with unique names, one folder', () async {
    final c = cubit();
    await c.download(_design);
    expect(engine.job!.folder, _folder);
    expect(engine.job!.files, [
      (name: 'rose.dst', url: 'a'),
      (name: 'Rose (2).dst', url: 'b'),
      (name: 'rose.emb', url: 'c'),
    ]);
    expect(c.state.isRunning, isTrue);
    engine.now = _done;
    await c.stream.firstWhere((s) => !s.isRunning);
    expect(c.state, _done);
    await c.close();
  });

  test('a single file is matched by its position on the server', () async {
    final c = cubit();
    await c.download(_design, only: _design.designFiles[1]);
    expect(engine.job!.files, [(name: 'Rose (2).dst', url: 'b')]);
    await c.close();
  });

  test('not owned, offline and refused storage are told apart', () async {
    repo.failure = const AuthenticationFailure('');
    final c = cubit();
    await c.download(_design);
    expect(c.state.status, DesignDownloadStatus.notOwned);
    repo.failure = const ServerFailure('');
    await c.download(_design);
    expect(c.state.status, DesignDownloadStatus.networkError);
    repo.failure = null;
    engine.allowed = false;
    await c.download(_design);
    expect(c.state.status, DesignDownloadStatus.saveError);
    expect(engine.job, isNull);
  });

  test('a reopened app picks up a running download', () async {
    engine.now = const DesignDownload(
      status: DesignDownloadStatus.running,
      designId: 'd1',
      fraction: 0.4,
    );
    final c = cubit();
    await c.reconnect();
    expect(c.state.fraction, 0.4);
    engine.now = _done;
    await c.stream.firstWhere((s) => !s.isRunning);
    expect(c.state.folder, _folder);
    await c.close();
  });

  test('Android status is read correctly', () async {
    const channel = MethodChannel('shree_krishna_emb/downloads');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var state = 'running';
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {
        'state': state,
        'designId': 'd1',
        'folder': _folder,
        'total': 3,
        'current': 2,
        'percent': 50,
      },
    );
    final running = await AndroidDownloadEngine().status();
    expect(running!.isRunning, isTrue);
    expect((running.current, running.total, running.fraction), (2, 3, 0.5));
    expect(running.folder, isNull);
    state = 'done';
    expect((await AndroidDownloadEngine().status())!.folder, _folder);
    state = 'save';
    expect(
      (await AndroidDownloadEngine().status())!.status,
      DesignDownloadStatus.saveError,
    );
  });

  group('iOS engine', () {
    late Directory root;
    final results = <bool>[];
    setUp(() {
      root = Directory.systemTemp.createTempSync('dl_test');
      results.clear();
    });
    tearDown(() => root.deleteSync(recursive: true));

    Future<DesignDownload> run({String? failUrl}) async {
      final temp = Directory('${root.path}/tmp')..createSync();
      final e = InAppDownloadEngine(
        notify: (_, success) async => results.add(success),
        tempDir: () async => temp,
        documentsDir: () async => root,
        fetch: (url, path, onProgress) async {
          if (url == failUrl) throw const SocketException('offline');
          File(path).writeAsStringSync('content-$url');
        },
      );
      await e.start(
        const DesignDownloadJob(
          designId: 'd1',
          designName: 'Z',
          folder: _folder,
          files: [(name: 'a.dst', url: 'a'), (name: 'b.dst', url: 'b')],
        ),
      );
      while (results.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(temp.listSync(), isEmpty);
      return (await e.status())!;
    }

    test('saves all files', () async {
      expect((await run()).status, DesignDownloadStatus.done);
      expect(
        File('${root.path}/$_folder/b.dst').readAsStringSync(),
        'content-b',
      );
      expect(results, [true]);
    });

    test('a dropped connection saves nothing', () async {
      final s = await run(failUrl: 'b');
      expect(s.status, DesignDownloadStatus.networkError);
      expect(Directory('${root.path}/$_folder').existsSync(), isFalse);
      expect(results, [false]);
    });
  });

  test('links from the server are parsed', () {
    final links = DesignFilesRepositoryImpl.parseLinks({
      'files': [
        <Object?, Object?>{
          'index': 1,
          'format': 'DST',
          'name': 'x',
          'url': 'u',
        },
      ],
    });
    expect(links, const [
      DesignFileLink(index: 1, format: 'DST', name: 'x', url: 'u'),
    ]);
  });

  test('formats show how many files they hold', () {
    expect(_design.formatsForDisplay, ['DST (2)', 'EMB']);
  });

  test('only download notifications open a folder', () {
    expect(
      NotificationService.downloadFolderFromPayload('folder:$_folder'),
      _folder,
    );
    expect(NotificationService.downloadFolderFromPayload('design9'), isNull);
    expect(NotificationService.downloadFolderFromPayload(null), isNull);
  });

  testWidgets('section fits 320px, shows progress, opens the folder', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = cubit();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DesignDownloadsSection(design: _design, cubit: c),
          ),
        ),
      ),
    );
    expect(find.text('Download all 3 files'), findsOneWidget);
    await t.tap(find.text('Download all 3 files'));
    await t.pump();
    expect(find.textContaining('You can close the app'), findsOneWidget);
    engine.now = _done;
    await t.pump(const Duration(milliseconds: 20));
    await t.pump();
    await t.tap(find.text('Open Folder'));
    expect(engine.opened, _folder);
    expect(t.takeException(), isNull);
    await c.close();
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('iPhone users are asked to stay on the app', (t) async {
    final c = cubit();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: SingleChildScrollView(
            child: DesignDownloadsSection(design: _design, cubit: c),
          ),
        ),
      ),
    );
    await t.tap(find.text('Download all 3 files'));
    await t.pump();
    expect(find.textContaining('Please stay on the app'), findsWidgets);
    expect(find.textContaining('You can close the app'), findsNothing);
    await c.close();
    await t.pump(const Duration(seconds: 10));
  });
}
