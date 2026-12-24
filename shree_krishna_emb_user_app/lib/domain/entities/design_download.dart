import 'package:equatable/equatable.dart';

enum DesignDownloadStatus {
  idle,
  running,
  done,
  notOwned,
  networkError,
  saveError,
}

/// A file the server let this user download, with a temporary [url].
class DesignFileLink extends Equatable {
  /// Position in the design's file list.
  final int index;
  final String format;
  final String name;
  final String url;

  const DesignFileLink({
    required this.index,
    required this.format,
    required this.name,
    required this.url,
  });

  @override
  List<Object?> get props => [index, format, name, url];
}

/// Everything needed to download one design into one phone folder.
class DesignDownloadJob {
  final String designId;
  final String designName;

  /// Relative to the phone's Downloads folder.
  final String folder;
  final List<({String name, String url})> files;

  const DesignDownloadJob({
    required this.designId,
    required this.designName,
    required this.folder,
    required this.files,
  });
}

/// Progress of the current (or last) design download.
class DesignDownload extends Equatable {
  final DesignDownloadStatus status;
  final String? designId;
  final int current;
  final int total;
  final double fraction;

  /// Where the files went, relative to Downloads. Set when done.
  final String? folder;

  const DesignDownload({
    this.status = DesignDownloadStatus.idle,
    this.designId,
    this.current = 1,
    this.total = 1,
    this.fraction = 0,
    this.folder,
  });

  bool get isRunning => status == DesignDownloadStatus.running;

  @override
  List<Object?> get props => [
    status,
    designId,
    current,
    total,
    fraction,
    folder,
  ];
}
