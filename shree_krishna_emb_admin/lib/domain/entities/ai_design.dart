import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';

/// Generated photos are saved under this name, so they can be told apart.
const String kAiPhotoName = 'ai-model-photo.jpg';

/// The AI only reads pictures from our own Storage, not from other websites.
bool isStoredImageUrl(String url) =>
    Uri.tryParse(url)?.host == 'firebasestorage.googleapis.com';

/// A real design photo the AI can work from, not one it made earlier.
bool isAiSourcePhoto(String url) =>
    isStoredImageUrl(url) && !url.contains(kAiPhotoName);

/// What the server found in an EMB file. The numbers are read from the file;
/// only the suggested name and description are written by AI.
class DesignFileInfo extends Equatable {
  final String? title;
  final int stitchCount;
  final int colorCount;
  final int heightMm;
  final int widthMm;
  final List<String> threadColors;

  /// The small picture stored inside the file, as a JPEG.
  final Uint8List? preview;

  /// False when [preview] is only a rough shape, too small to draw from.
  final bool previewIsClear;
  final String? suggestedName;
  final String? suggestedDescription;

  /// Why the AI wrote no name and description, when it didn't.
  final String? aiNote;

  const DesignFileInfo({
    this.title,
    this.stitchCount = 0,
    this.colorCount = 0,
    this.heightMm = 0,
    this.widthMm = 0,
    this.threadColors = const [],
    this.preview,
    this.previewIsClear = false,
    this.suggestedName,
    this.suggestedDescription,
    this.aiNote,
  });

  /// Saved on the design and shown to buyers, e.g. "2 colors".
  String get colorText => colorCount == 0
      ? ''
      : colorCount == 1
      ? '1 color'
      : '$colorCount colors';

  @override
  List<Object?> get props => [
    title,
    stitchCount,
    colorCount,
    heightMm,
    widthMm,
    threadColors,
    preview,
    previewIsClear,
    suggestedName,
    suggestedDescription,
    aiNote,
  ];
}

/// What the person approved in the AI dialog, ready to put in the form.
class AiDesignResult {
  /// The approved model photo, already in the Media Library.
  final String? coverUrl;

  /// The real design photo the picture was made from.
  final String? photoUrl;
  final DesignFileRef? file;
  final DesignFileInfo? info;
  final String name;
  final String description;

  const AiDesignResult({
    this.coverUrl,
    this.photoUrl,
    this.file,
    this.info,
    this.name = '',
    this.description = '',
  });
}
