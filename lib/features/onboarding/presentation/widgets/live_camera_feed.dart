import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:permission_handler/permission_handler.dart';

/// Where the live viewfinder currently stands.
enum LiveCameraStatus {
  /// Nothing has been requested yet (or the preview was stopped).
  idle,

  /// The camera is opening, or the permission dialog is on screen.
  starting,

  /// Frames are arriving and [LiveCameraFeed.frame] can be painted.
  live,

  /// The user refused camera access for this app.
  denied,

  /// No camera is available, or the platform cannot stream raw frames.
  unavailable,
}

/// A tiny, self-contained bridge between the device camera and the 3D phone.
///
/// `flutter_scene` captures its hosted widget by rasterizing it off-screen, so
/// a platform [Texture] (what `CameraPreview` uses) would come out empty. This
/// class therefore asks the camera for raw frames, converts the newest one to
/// RGBA on the UI isolate, and publishes it as a plain [ui.Image] that a
/// `RawImage` inside the captured screen can paint.
///
/// The feed is deliberately lazy: constructing it never touches a plugin, and
/// [start] is only called while the camera beat is on screen. Desktop and web
/// builds make no camera calls at all; platforms without the plugin fail into
/// the designed fallback instead of breaking the welcome screen.
class LiveCameraFeed extends ChangeNotifier {
  static const Duration _frameInterval = Duration(milliseconds: 90);

  CameraController? _controller;
  ui.Image? _frame;
  LiveCameraStatus _status = LiveCameraStatus.idle;

  int _session = 0;
  int _sensorOrientation = 90;
  bool _running = false;
  bool _disposed = false;
  bool _permissionRequested = false;
  bool _converting = false;
  DateTime _lastFrameAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// The newest viewfinder frame, or null until the first one arrives.
  ///
  /// Kept alive after [stop] so the "captured" product preview can show the
  /// last real frame while the rest of the sequence plays.
  ui.Image? get frame => _frame;

  LiveCameraStatus get status => _status;

  bool get isLive => _status == LiveCameraStatus.live && _frame != null;

  /// Whether raw streaming is available on this platform at all.
  static bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Opens the back camera and starts streaming. Safe to call repeatedly.
  Future<void> start() async {
    if (_disposed || !isSupported || _running) return;

    _running = true;
    final session = ++_session;
    _setStatus(LiveCameraStatus.starting);

    try {
      final permission = await _ensurePermission();
      if (!_isCurrent(session)) return;
      if (!permission) {
        _setStatus(LiveCameraStatus.denied);
        _running = false;
        return;
      }

      final cameras = await availableCameras();
      if (!_isCurrent(session)) return;
      if (cameras.isEmpty) {
        _setStatus(LiveCameraStatus.unavailable);
        _running = false;
        return;
      }

      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      _sensorOrientation = camera.sensorOrientation;

      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await controller.initialize();
      if (!_isCurrent(session)) {
        await controller.dispose();
        return;
      }
      _controller = controller;

      // Auto focus/exposure are best-effort: some lenses report "unsupported".
      try {
        await controller.setFocusMode(FocusMode.auto);
      } catch (_) {}
      try {
        await controller.setExposureMode(ExposureMode.auto);
      } catch (_) {}

      await controller.startImageStream((image) => _onFrame(image, session));
      if (!_isCurrent(session)) return;
      _setStatus(LiveCameraStatus.live);
    } catch (error, stackTrace) {
      debugPrint('Live camera preview unavailable: $error');
      debugPrint('$stackTrace');
      if (_isCurrent(session)) {
        _setStatus(LiveCameraStatus.unavailable);
        await _disposeController();
        _running = false;
      }
    }
  }

  /// Releases the camera (and its LED) as soon as the beat is over.
  Future<void> stop() async {
    _session++;
    _running = false;
    if (_status != LiveCameraStatus.idle) {
      _setStatus(LiveCameraStatus.idle);
    }
    await _disposeController();
  }

  Future<bool> _ensurePermission() async {
    var status = await Permission.camera.status;
    if (status.isGranted) return true;

    // Ask once, automatically. A refusal is remembered so the animation does
    // not throw a system dialog at the visitor on every loop.
    if (!_permissionRequested) {
      _permissionRequested = true;
      status = await Permission.camera.request();
    }
    return status.isGranted;
  }

  Future<void> _disposeController() async {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
    try {
      await controller.dispose();
    } catch (_) {}
  }

  bool _isCurrent(int session) => !_disposed && session == _session;

  void _setStatus(LiveCameraStatus value) {
    if (_disposed || _status == value) return;
    _status = value;
    notifyListeners();
  }

  void _onFrame(CameraImage image, int session) {
    if (!_isCurrent(session) || _converting) return;

    final now = DateTime.now();
    if (now.difference(_lastFrameAt) < _frameInterval) return;
    _lastFrameAt = now;
    _converting = true;

    try {
      final converted = _convert(image, _quarterTurnsFor(image));
      if (converted == null) {
        _converting = false;
        return;
      }

      ui.decodeImageFromPixels(
        converted.bytes,
        converted.width,
        converted.height,
        ui.PixelFormat.rgba8888,
        (ui.Image frame) {
          _converting = false;
          if (!_isCurrent(session)) {
            frame.dispose();
            return;
          }
          final previous = _frame;
          _frame = frame;
          notifyListeners();
          if (previous != null) {
            // The widget tree may still be painting the previous frame this
            // turn; let the next frame finish before releasing its memory.
            SchedulerBinding.instance.addPostFrameCallback((_) {
              previous.dispose();
            });
          }
        },
      );
    } catch (error) {
      _converting = false;
      debugPrint('Live camera frame conversion failed: $error');
    }
  }

  /// Camera buffers arrive in sensor orientation. Portrait is what the phone
  /// screen shows, so rotate landscape buffers into it.
  int _quarterTurnsFor(CameraImage image) {
    final orientation = (_sensorOrientation % 360 + 360) % 360;
    var turns = switch (orientation) {
      90 => 1,
      180 => 2,
      270 => 3,
      _ => 0,
    };

    // The display may already have been rotated by the platform. The
    // get-started page is portrait-first; for a buffer that is already taller
    // than it is wide, only a 180° flip ever makes sense.
    if (image.width < image.height) {
      turns = turns == 2 ? 2 : 0;
    }
    return turns;
  }

  _RgbaFrame? _convert(CameraImage image, int quarterTurns) {
    final sourceWidth = image.width;
    final sourceHeight = image.height;
    if (sourceWidth <= 0 || sourceHeight <= 0) return null;

    final swap = quarterTurns.isOdd;
    final width = swap ? sourceHeight : sourceWidth;
    final height = swap ? sourceWidth : sourceHeight;
    final bytes = Uint8List(width * height * 4);

    final planes = image.planes;
    final format = image.format.group;

    // CameraX reports NV21 streamed frames as `yuv420` but packs them into a
    // single interleaved plane, so plane count is the reliable signal.
    if (format == ImageFormatGroup.bgra8888 && planes.isNotEmpty) {
      _writeBgra(bytes, image, quarterTurns, width, height);
    } else if (format == ImageFormatGroup.nv21 && planes.length == 1) {
      _writeNv21(bytes, image, quarterTurns, width, height);
    } else if (format == ImageFormatGroup.yuv420 && planes.length == 1) {
      _writeNv21(bytes, image, quarterTurns, width, height);
    } else if (format == ImageFormatGroup.yuv420 && planes.length >= 3) {
      _writeYuv420(bytes, image, quarterTurns, width, height);
    } else {
      return null;
    }

    return _RgbaFrame(bytes, width, height);
  }

  void _writeNv21(
    Uint8List out,
    CameraImage image,
    int quarterTurns,
    int width,
    int height,
  ) {
    final sourceWidth = image.width;
    final sourceHeight = image.height;
    final plane = image.planes.first;
    final source = plane.bytes;
    final rowStride = plane.bytesPerRow;
    final uvStart = sourceWidth * sourceHeight;

    for (var dy = 0; dy < height; dy++) {
      for (var dx = 0; dx < width; dx++) {
        final (sx, sy) = _sourceAt(
          dx,
          dy,
          sourceWidth,
          sourceHeight,
          quarterTurns,
        );
        final y = source[sy * rowStride + sx];
        final uv = uvStart + (sy >> 1) * sourceWidth + ((sx >> 1) << 1);
        final v = source[uv];
        final u = source[uv + 1];
        _writeRgb(out, (dy * width + dx) * 4, y, u, v);
      }
    }
  }

  void _writeYuv420(
    Uint8List out,
    CameraImage image,
    int quarterTurns,
    int width,
    int height,
  ) {
    final sourceWidth = image.width;
    final sourceHeight = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];
    final uStep = uPlane.bytesPerPixel ?? 1;
    final vStep = vPlane.bytesPerPixel ?? 1;

    for (var dy = 0; dy < height; dy++) {
      for (var dx = 0; dx < width; dx++) {
        final (sx, sy) = _sourceAt(
          dx,
          dy,
          sourceWidth,
          sourceHeight,
          quarterTurns,
        );
        final y = yPlane.bytes[sy * yPlane.bytesPerRow + sx];
        final cx = sx >> 1;
        final cy = sy >> 1;
        final u = uPlane.bytes[cy * uPlane.bytesPerRow + cx * uStep];
        final v = vPlane.bytes[cy * vPlane.bytesPerRow + cx * vStep];
        _writeRgb(out, (dy * width + dx) * 4, y, u, v);
      }
    }
  }

  void _writeBgra(
    Uint8List out,
    CameraImage image,
    int quarterTurns,
    int width,
    int height,
  ) {
    final sourceWidth = image.width;
    final sourceHeight = image.height;
    final plane = image.planes.first;
    final source = plane.bytes;
    final rowStride = plane.bytesPerRow;
    final pixelStride = plane.bytesPerPixel ?? 4;

    for (var dy = 0; dy < height; dy++) {
      for (var dx = 0; dx < width; dx++) {
        final (sx, sy) = _sourceAt(
          dx,
          dy,
          sourceWidth,
          sourceHeight,
          quarterTurns,
        );
        final offset = sy * rowStride + sx * pixelStride;
        final o = (dy * width + dx) * 4;
        out[o] = source[offset + 2]; // R
        out[o + 1] = source[offset + 1]; // G
        out[o + 2] = source[offset]; // B
        out[o + 3] = 255;
      }
    }
  }

  /// Maps a destination pixel back to its source pixel for one of the four
  /// right-angle rotations.
  static (int, int) _sourceAt(
    int dx,
    int dy,
    int sourceWidth,
    int sourceHeight,
    int quarterTurns,
  ) {
    return switch (quarterTurns) {
      1 => (dy, sourceHeight - 1 - dx),
      2 => (sourceWidth - 1 - dx, sourceHeight - 1 - dy),
      3 => (sourceWidth - 1 - dy, dx),
      _ => (dx, dy),
    };
  }

  static void _writeRgb(Uint8List out, int offset, int y, int u, int v) {
    final uu = u - 128;
    final vv = v - 128;
    final r = y + ((1436 * vv) >> 10);
    final g = y - ((352 * uu + 731 * vv) >> 10);
    final b = y + ((1814 * uu) >> 10);
    out[offset] = _clamp8(r);
    out[offset + 1] = _clamp8(g);
    out[offset + 2] = _clamp8(b);
    out[offset + 3] = 255;
  }

  static int _clamp8(int value) {
    if (value < 0) return 0;
    if (value > 255) return 255;
    return value;
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    _running = false;
    _disposeController();
    _frame?.dispose();
    _frame = null;
    super.dispose();
  }
}

class _RgbaFrame {
  const _RgbaFrame(this.bytes, this.width, this.height);

  final Uint8List bytes;
  final int width;
  final int height;
}
