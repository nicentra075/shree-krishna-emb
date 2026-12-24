import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';
import 'package:shree_krishna_emb/domain/services/design_download_engine.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';

/// Hands the download to Android (DesignDownloadWorker), which carries on when
/// the app is in the background or closed.
class AndroidDownloadEngine implements DesignDownloadEngine {
  static const _channel = MethodChannel('shree_krishna_emb/downloads');

  @override
  Future<bool> start(DesignDownloadJob job) async {
    if (await _channel.invokeMethod<bool>('prepare') != true) return false;
    final strings = AppLocalization.strings;
    // False means one is already running; its progress is shown instead.
    await _channel.invokeMethod<bool>(
      'start',
      jsonEncode({
        'designId': job.designId,
        'designName': job.designName,
        'folder': job.folder,
        'files': [
          for (final f in job.files) {'name': f.name, 'url': f.url},
        ],
        // The app may be closed by then, so the texts travel with the job.
        'channelName': strings.downloadsChannel,
        'progressTitle': strings.downloadingDesign(job.designName),
        'doneTitle': strings.downloadComplete,
        'doneText': strings.downloadCompleteBody(job.designName),
        'failedText': strings.downloadFailed,
      }),
    );
    return true;
  }

  @override
  Future<DesignDownload?> status() async {
    final map = await _channel.invokeMapMethod<String, dynamic>('status');
    if (map == null) return null;
    final status = switch (map['state']) {
      'running' => DesignDownloadStatus.running,
      'done' => DesignDownloadStatus.done,
      'save' => DesignDownloadStatus.saveError,
      _ => DesignDownloadStatus.networkError,
    };
    final done = status == DesignDownloadStatus.done;
    return DesignDownload(
      status: status,
      designId: map['designId'] as String,
      current: map['current'] as int,
      total: map['total'] as int,
      fraction: done ? 1 : (map['percent'] as int) / 100,
      folder: done ? map['folder'] as String : null,
    );
  }

  @override
  Future<bool> openFolder(String folder) async =>
      await _channel.invokeMethod<bool>('openFolder', folder) ?? false;
}
