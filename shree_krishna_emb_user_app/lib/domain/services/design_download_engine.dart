import 'package:shree_krishna_emb/domain/entities/design_download.dart';

/// Runs one download at a time and shows it in the phone's notifications.
abstract class DesignDownloadEngine {
  /// Starts [job]. False when the user refused storage access.
  Future<bool> start(DesignDownloadJob job);

  /// The current or last download, or null when there is none.
  Future<DesignDownload?> status();

  /// Opens [folder] in the phone's Files app. False when nothing can open it.
  Future<bool> openFolder(String folder);
}
