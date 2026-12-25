import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Asks where to save [bytes]; false when the person cancels.
Future<bool> saveBytes(Uint8List bytes, String filename) async {
  final path = await FilePicker.platform.saveFile(
    fileName: filename,
    bytes: bytes,
  );
  if (path == null) return false;
  // Phones write the bytes themselves; desktop only returns the chosen path.
  if (!Platform.isAndroid && !Platform.isIOS) {
    await File(path).writeAsBytes(bytes);
  }
  return true;
}
