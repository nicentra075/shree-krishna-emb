import 'package:shree_krishna_core/config/brand_config.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';

/// Folder and file names for a downloaded design:
/// `Downloads/<brand>/<design name (code)>/<files>`.
abstract final class DesignPackageNames {
  /// Folder for a design, relative to the phone's Downloads folder.
  static String folderFor({required String name, String? code}) {
    final design = (code ?? '').trim().isEmpty ? name : '$name ($code)';
    return '${_safe(BrandConfig.current.appName)}/${_safe(design)}';
  }

  /// Usable, unique file names in the same order as [files].
  static List<String> fileNamesFor(List<DesignFileLink> files) {
    final used = <String>{};
    return files.map((f) {
      var name = _safe(f.name.isEmpty ? 'design' : f.name);
      if (!name.contains('.') && f.format.isNotEmpty) {
        name = '$name.${f.format.toLowerCase()}';
      }
      final dot = name.lastIndexOf('.');
      final base = dot > 0 ? name.substring(0, dot) : name;
      final ext = dot > 0 ? name.substring(dot) : '';
      var candidate = name;
      for (var n = 2; !used.add(candidate.toLowerCase()); n++) {
        candidate = '$base ($n)$ext';
      }
      return candidate;
    }).toList();
  }

  static String _safe(String value) {
    final cleaned = value
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
    if (cleaned.isEmpty) return 'design';
    final chars = cleaned.runes.toList();
    if (chars.length <= 60) return cleaned;
    // Shorten the middle, keeping the extension or code at the end.
    return String.fromCharCodes([
      ...chars.take(42),
      ...chars.skip(chars.length - 18),
    ]);
  }
}
