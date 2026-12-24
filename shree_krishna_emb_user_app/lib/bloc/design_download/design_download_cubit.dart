import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_core/errors/failures.dart';
import 'package:shree_krishna_emb/core/utils/app_logger.dart';
import 'package:shree_krishna_emb/core/utils/design_package_names.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_catalog_query_datasource.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';
import 'package:shree_krishna_emb/domain/repositories/design_files_repository.dart';
import 'package:shree_krishna_emb/domain/services/design_download_engine.dart';

/// Starts design downloads and follows their progress. The engine does the
/// work, so a download outlives this cubit, the screen and (on Android) the
/// app; [reconnect] picks it up again.
class DesignDownloadCubit extends Cubit<DesignDownload> {
  final DesignFilesRepository _repository;
  final DesignDownloadEngine _engine;
  final Duration _pollEvery;
  Timer? _timer;
  bool _polling = false;

  DesignDownloadCubit({
    required DesignFilesRepository repository,
    required DesignDownloadEngine engine,
    Duration pollEvery = const Duration(milliseconds: 500),
  }) : _repository = repository,
       _engine = engine,
       _pollEvery = pollEvery,
       super(const DesignDownload());

  /// Shows a download that was started before the app was closed.
  Future<void> reconnect() async {
    if (state.isRunning) return;
    try {
      final last = await _engine.status();
      if (isClosed || last == null || state.isRunning) return;
      // An old failure was already reported in the notifications.
      if (last.isRunning || last.status == DesignDownloadStatus.done) {
        emit(last);
      }
      if (last.isRunning) _follow();
    } catch (e) {
      AppLogger.logError('Reading the download status failed', error: e);
    }
  }

  /// Downloads [only] (or every file) of [design]. Ignored while another
  /// download is running.
  Future<void> download(DesignDetail design, {DesignFileDownload? only}) async {
    if (state.isRunning) return;
    void show(DesignDownloadStatus status) {
      if (isClosed) return;
      emit(
        DesignDownload(
          status: status,
          designId: design.id,
          total: only == null ? design.designFiles.length : 1,
        ),
      );
    }

    show(DesignDownloadStatus.running);
    final result = await _repository.getLinks(design.id);
    final links = result.fold((failure) {
      show(
        failure is AuthenticationFailure
            ? DesignDownloadStatus.notOwned
            : DesignDownloadStatus.networkError,
      );
      return null;
    }, (links) => links);
    if (links == null) return;

    // Name against the full list so a single file gets the same name it has
    // in the full package.
    final names = DesignPackageNames.fileNamesFor(links);
    final files = [
      for (final (i, link) in links.indexed)
        if (only == null || link.index == only.index)
          (name: names[i], url: link.url),
    ];
    if (files.isEmpty) {
      show(DesignDownloadStatus.networkError);
      return;
    }
    try {
      final started = await _engine.start(
        DesignDownloadJob(
          designId: design.id,
          designName: design.name,
          folder: DesignPackageNames.folderFor(
            name: design.name,
            code: design.code,
          ),
          files: files,
        ),
      );
      if (!started) {
        show(DesignDownloadStatus.saveError);
        return;
      }
    } catch (e) {
      AppLogger.logError('Starting the download failed', error: e);
      show(DesignDownloadStatus.saveError);
      return;
    }
    _follow();
  }

  void _follow() {
    _timer?.cancel();
    if (isClosed) return;
    _timer = Timer.periodic(_pollEvery, (_) => _poll());
  }

  Future<void> _poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final now = await _engine.status();
      if (isClosed) return;
      emit(now ?? const DesignDownload());
      if (!state.isRunning) _timer?.cancel();
    } catch (e) {
      AppLogger.logError('Reading the download status failed', error: e);
    } finally {
      _polling = false;
    }
  }

  Future<bool> openFolder(String folder) async {
    try {
      return await _engine.openFolder(folder);
    } catch (e) {
      AppLogger.logError('Opening the download folder failed', error: e);
      return false;
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
