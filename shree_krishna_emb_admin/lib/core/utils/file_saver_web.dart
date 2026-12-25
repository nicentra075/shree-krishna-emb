import 'dart:js_interop';
import 'dart:typed_data';

import 'package:shree_krishna_emb_admin/core/utils/csv_download_web.dart';
import 'package:web/web.dart' as web;

/// Saves [bytes] as [filename] through a browser download.
Future<bool> saveBytes(Uint8List bytes, String filename) async {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/octet-stream'),
  );
  final url = web.URL.createObjectURL(blob);
  // Released later: the browser may still be reading it when the click returns.
  Future.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
  return startDownload(url, filename);
}
