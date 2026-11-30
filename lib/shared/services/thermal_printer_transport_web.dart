import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:posfrontend/shared/services/bluetooth_printer_candidate.dart';
import 'package:posfrontend/shared/services/print_output_exception.dart';

/// The browser has no raw TCP client and no classic Bluetooth SPP, so
/// Bluetooth stays disabled here. Wi-Fi is possible through the local print
/// bridge: the browser posts the ESC/POS bytes to `127.0.0.1:18080` and the
/// bridge forwards them to the printer on the LAN.
const bool isSupported = false;
const bool isWifiSupported = true;

const String _bridgeOrigin = 'http://127.0.0.1:18080';

final Dio _printClient = Dio(
  BaseOptions(
    connectTimeout: const Duration(seconds: 4),
    sendTimeout: const Duration(seconds: 4),
    receiveTimeout: const Duration(seconds: 4),
    headers: const {'Content-Type': 'application/json'},
  ),
);

final Dio _probeClient = Dio(
  BaseOptions(
    connectTimeout: const Duration(milliseconds: 700),
    sendTimeout: const Duration(milliseconds: 700),
    receiveTimeout: const Duration(milliseconds: 700),
  ),
);

Future<bool> pingWifiBridge() async {
  try {
    final response = await _probeClient.get<Map<String, dynamic>>(
      '$_bridgeOrigin/ping',
    );
    return response.statusCode == 200 && response.data?['ok'] == true;
  } catch (_) {
    return false;
  }
}

Future<void> sendToWifi({
  required String host,
  required int port,
  required List<int> bytes,
}) async {
  try {
    final response = await _printClient.post<Map<String, dynamic>>(
      '$_bridgeOrigin/print',
      data: {
        'host': host,
        'port': port,
        'bytesBase64': base64Encode(bytes),
      },
    );
    final body = response.data;
    if (response.statusCode == 200 && body?['ok'] == true) return;

    final error = body?['error']?.toString() ?? 'unknown bridge error';
    throw PrintOutputException('Wi-Fi print bridge error: $error');
  } on DioException catch (e) {
    throw PrintOutputException(_bridgeFailureMessage(e));
  }
}

String _bridgeFailureMessage(DioException error) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return 'The Wi-Fi print bridge did not respond. '
          'Start it on this computer and try again.';
    case DioExceptionType.connectionError:
      return 'Wi-Fi print bridge is not running. '
          'Download and start Wi-Fi setup from Print Settings, '
          'or open the POS web app at http://localhost.';
    default:
      return 'The Wi-Fi print bridge could not send the receipt: '
          '${error.message ?? 'unknown error'}.';
  }
}

Future<void> sendToBluetooth({
  required String address,
  required List<int> bytes,
}) async {
  throw const PrintOutputException(
    'Bluetooth printing is not available in the browser.',
  );
}

Future<List<BluetoothPrinterCandidate>> listPaired() async {
  throw const PrintOutputException(
    'Bluetooth printing is not available in the browser.',
  );
}
