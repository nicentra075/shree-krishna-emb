import 'package:web/web.dart' as web;

/// Starts a browser download of [dataUrl] as [filename].
bool startDownload(String dataUrl, String filename) {
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = dataUrl
    ..download = filename
    ..style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  return true;
}
