import 'package:url_launcher/url_launcher.dart';

/// Non-web stub: the bridge is Windows-only and served from the web build's
/// `web/` directory, so off-web the only sane action is to hand the URL to the
/// OS. The button is hidden off-web anyway.
abstract final class WifiBridgeDownload {
  WifiBridgeDownload._();

  static const fileName = 'wifi-print-bridge.zip';

  static Uri get fileUri =>
      Uri.parse('${Uri.base.origin}/wifi-print-bridge.zip');

  static Future<bool> open() async {
    try {
      return await launchUrl(fileUri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}
