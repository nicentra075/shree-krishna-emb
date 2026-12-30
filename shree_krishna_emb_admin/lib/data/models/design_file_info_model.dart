import 'dart:convert';

import 'package:shree_krishna_emb_admin/domain/entities/ai_design.dart';

class DesignFileInfoModel extends DesignFileInfo {
  const DesignFileInfoModel({
    super.title,
    super.stitchCount,
    super.colorCount,
    super.heightMm,
    super.widthMm,
    super.threadColors,
    super.preview,
    super.previewIsClear,
    super.suggestedName,
    super.suggestedDescription,
    super.aiNote,
  });

  /// Reply of the `readDesignFile` Cloud Function.
  factory DesignFileInfoModel.fromFirebaseJson(Map<String, dynamic> json) {
    int number(String key) => (json[key] as num?)?.toInt() ?? 0;
    final preview = json['previewBase64'] as String?;
    return DesignFileInfoModel(
      title: json['title'] as String?,
      stitchCount: number('stitchCount'),
      colorCount: number('colorCount'),
      heightMm: number('heightMm'),
      widthMm: number('widthMm'),
      threadColors: [
        for (final c in json['threadColors'] as List? ?? const []) c.toString(),
      ],
      preview: preview == null ? null : base64Decode(preview),
      previewIsClear: json['previewIsClear'] == true,
      suggestedName: json['suggestedName'] as String?,
      suggestedDescription: json['suggestedDescription'] as String?,
      aiNote: json['aiNote'] as String?,
    );
  }

  Map<String, dynamic> toFirebaseJson() => {
    'title': title,
    'stitchCount': stitchCount,
    'colorCount': colorCount,
    'heightMm': heightMm,
    'widthMm': widthMm,
    'threadColors': threadColors,
    'previewBase64': preview == null ? null : base64Encode(preview!),
    'previewIsClear': previewIsClear,
    'suggestedName': suggestedName,
    'suggestedDescription': suggestedDescription,
    'aiNote': aiNote,
  };

  factory DesignFileInfoModel.fromApiJson(Map<String, dynamic> json) =>
      DesignFileInfoModel.fromFirebaseJson(json);

  Map<String, dynamic> toApiJson() => toFirebaseJson();
}
