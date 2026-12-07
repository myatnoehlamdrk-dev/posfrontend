import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Web implementation: an `<a download>` click is far more reliable for a zip
/// asset than `launchUrl`, which browser popup blockers and MIME handling often
/// report as a failure even after the download started.
abstract final class WifiBridgeDownload {
  WifiBridgeDownload._();

  /// The asset's name inside `web/`, and the URL path it is served under.
  static const fileName = 'wifi-print-bridge.zip';

  /// [Uri.base] carries the hash-route fragment, which must not leak into the
  /// file path, so only the leaf of the path is replaced while the scheme,
  /// host and any hosting sub-path are kept.
  static Uri get fileUri {
    final base = Uri.base;
    final path = base.path;
    final cut = path.lastIndexOf('/');
    final dir = cut < 0 ? '/' : path.substring(0, cut + 1);
    return Uri.parse('${base.origin}$dir$fileName');
  }

  /// Starts the download, falling back to `url_launcher` if JS throws.
  static Future<bool> open() async {
    if (kIsWeb) {
      try {
        _downloadViaAnchor(fileUri.toString());
        return true;
      } catch (_) {
        // Fall through to url_launcher.
      }
    }
    try {
      return await launchUrl(fileUri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}

/// Top-level because `@JS` is not allowed on members of a non-interop class.
@JS('eval')
external void _eval(String code);

void _downloadViaAnchor(String href) {
  final safe = href.replaceAll("'", r"\'");
  _eval(
    "var a=document.createElement('a');"
    "a.href='$safe';"
    "a.download='wifi-print-bridge.zip';"
    "a.rel='noopener';"
    "document.body.appendChild(a);"
    "a.click();"
    "document.body.removeChild(a);",
  );
}
