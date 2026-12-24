import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shree_krishna_emb/core/utils/app_logger.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';
import 'package:shree_krishna_emb/domain/services/design_download_engine.dart';
import 'package:url_launcher/url_launcher.dart';

typedef FileFetcher =
    Future<void> Function(
      String url,
      String savePath,
      void Function(double fraction) onProgress,
    );

/// iOS: downloads while the app is open, into the app's own folder in the
/// Files app ("On My iPhone").
class InAppDownloadEngine implements DesignDownloadEngine {
  final FileFetcher _fetch;
  final Future<Directory> Function() _tempDir;
  final Future<Directory> Function() _documentsDir;
  final Future<void> Function(DesignDownloadJob job, bool success) _notify;

  InAppDownloadEngine({
    required Future<void> Function(DesignDownloadJob job, bool success) notify,
    FileFetcher? fetch,
    Future<Directory> Function()? tempDir,
    Future<Directory> Function()? documentsDir,
  }) : _notify = notify,
       _fetch = fetch ?? _dioFetch,
       _tempDir = tempDir ?? getTemporaryDirectory,
       _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  DesignDownload? _state;

  static Future<void> _dioFetch(
    String url,
    String savePath,
    void Function(double) onProgress,
  ) async {
    await Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),
    ).download(
      url,
      savePath,
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress(received / total);
      },
    );
  }

  @override
  Future<bool> start(DesignDownloadJob job) async {
    if (_state?.isRunning ?? false) return true;
    _report(job, DesignDownloadStatus.running);
    unawaited(_run(job));
    return true;
  }

  @override
  Future<DesignDownload?> status() async => _state;

  void _report(
    DesignDownloadJob job,
    DesignDownloadStatus status, {
    int index = 0,
    double part = 0,
  }) {
    final done = status == DesignDownloadStatus.done;
    _state = DesignDownload(
      status: status,
      designId: job.designId,
      current: index + 1,
      total: job.files.length,
      fraction: done ? 1 : (index + part) / job.files.length,
      folder: done ? job.folder : null,
    );
  }

  /// Fetches everything before saving anything, so a dropped connection never
  /// leaves an incomplete folder.
  Future<void> _run(DesignDownloadJob job) async {
    var failure = DesignDownloadStatus.networkError;
    Directory? temp;
    try {
      temp = await (await _tempDir()).createTemp('design_');
      for (var i = 0; i < job.files.length; i++) {
        _report(job, DesignDownloadStatus.running, index: i);
        await _fetch(
          job.files[i].url,
          '${temp.path}/$i',
          (p) => _report(job, DesignDownloadStatus.running, index: i, part: p),
        );
      }
      failure = DesignDownloadStatus.saveError;
      final target = await _folder(job.folder);
      await target.create(recursive: true);
      for (var i = 0; i < job.files.length; i++) {
        await File(
          '${temp.path}/$i',
        ).copy('${target.path}/${job.files[i].name}');
      }
      _report(job, DesignDownloadStatus.done);
    } catch (e) {
      AppLogger.logError('Design download failed', error: e);
      _report(job, failure);
    }
    try {
      await temp?.delete(recursive: true);
      await _notify(job, _state!.status == DesignDownloadStatus.done);
    } catch (e) {
      AppLogger.logError('Download clean-up failed', error: e);
    }
  }

  Future<Directory> _folder(String folder) async =>
      Directory('${(await _documentsDir()).path}/$folder');

  @override
  Future<bool> openFolder(String folder) async => launchUrl(
    Uri(scheme: 'shareddocuments', path: (await _folder(folder)).path),
  );
}
