import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

/// Flat vector illustrations for the password-recovery screens. All shapes are
/// drawn in code (no assets); [colorScheme] supplies accent, muted, ink, and
/// surface colours so the art matches the active app palette.

Color _muted(BuildContext context) => context.palette.textMuted;
Color _ink(BuildContext context) => context.palette.textPrimary;
Color _accent(BuildContext context) => context.palette.primary;

/// Forgot Password: white vertical smartphone overlapping a white document
/// card, with a blue rectangular speech bubble containing three asterisks.
class ForgotPasswordIllustration extends StatelessWidget {
  const ForgotPasswordIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ForgotPasswordPainter(
        accent: _accent(context),
        muted: _muted(context),
        ink: _ink(context),
      ),
    );
  }
}

class _ForgotPasswordPainter extends CustomPainter {
  const _ForgotPasswordPainter({
    required this.accent,
    required this.muted,
    required this.ink,
  });

  final Color accent;
  final Color muted;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outline = Paint()
      ..color = muted.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fillWhite = Paint()..color = Colors.white;
    final linePaint = Paint()
      ..color = muted.withValues(alpha: 0.45)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    // Document card.
    final docRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.04, h * 0.34, w * 0.44, h * 0.56),
      const Radius.circular(6),
    );
    canvas.drawRRect(docRect, fillWhite);
    canvas.drawRRect(docRect, outline);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, h * 0.40, w * 0.16, h * 0.07),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );
    for (var i = 0; i < 4; i++) {
      final y = h * 0.55 + i * h * 0.08;
      canvas.drawLine(
        Offset(w * 0.09, y),
        Offset(w * 0.10 + (i.isEven ? w * 0.26 : w * 0.20), y),
        linePaint,
      );
    }

    // Vertical smartphone.
    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.04, w * 0.34, h * 0.80),
      const Radius.circular(10),
    );
    canvas.drawRRect(phoneRect, fillWhite);
    canvas.drawRRect(phoneRect, outline);
    canvas.drawLine(
      Offset(w * 0.43, h * 0.10),
      Offset(w * 0.51, h * 0.10),
      Paint()
        ..color = muted.withValues(alpha: 0.6)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.34, h * 0.15, w * 0.26, h * 0.52),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white,
    );
    canvas.drawLine(
      Offset(w * 0.43, h * 0.76),
      Offset(w * 0.51, h * 0.76),
      Paint()
        ..color = muted.withValues(alpha: 0.6)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Speech bubble with three asterisks.
    final bubble = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.50, h * 0.22, w * 0.44, h * 0.30),
      const Radius.circular(5),
    );
    canvas.drawRRect(bubble, Paint()..color = accent);
    final tail = Path()
      ..moveTo(w * 0.56, h * 0.50)
      ..lineTo(w * 0.56, h * 0.60)
      ..lineTo(w * 0.66, h * 0.50)
      ..close();
    canvas.drawPath(tail, Paint()..color = accent);

    _drawAsterisks(
      canvas,
      center: Offset(w * 0.72, h * 0.37),
      color: Colors.white,
      spacing: w * 0.10,
      fontSize: h * 0.13,
      count: 3,
    );
  }

  @override
  bool shouldRepaint(covariant _ForgotPasswordPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.muted != muted ||
      oldDelegate.ink != ink;
}

/// Check inbox: envelope with opened flap and a green confirmation check.
class CheckInboxIllustration extends StatelessWidget {
  const CheckInboxIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CheckInboxPainter(
        accent: _accent(context),
        muted: _muted(context),
        ink: _ink(context),
      ),
    );
  }
}

class _CheckInboxPainter extends CustomPainter {
  const _CheckInboxPainter({
    required this.accent,
    required this.muted,
    required this.ink,
  });

  final Color accent;
  final Color muted;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..color = muted.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillWhite = Paint()..color = Colors.white;
    final accentLine = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Envelope body.
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.28, w * 0.58, h * 0.46),
      const Radius.circular(10),
    );
    canvas.drawRRect(body, fillWhite);
    canvas.drawRRect(body, outline);

    // Opened flap folding into the envelope.
    canvas.drawLine(
      Offset(w * 0.08, h * 0.30),
      Offset(w * 0.37, h * 0.50),
      accentLine,
    );
    canvas.drawLine(
      Offset(w * 0.66, h * 0.30),
      Offset(w * 0.37, h * 0.50),
      accentLine,
    );

    // A small inbox notch / content line.
    canvas.drawLine(
      Offset(w * 0.17, h * 0.61),
      Offset(w * 0.53, h * 0.61),
      Paint()
        ..color = muted.withValues(alpha: 0.35)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    // Confirmation check badge.
    final checkCenter = Offset(w * 0.78, h * 0.74);
    canvas.drawCircle(
      checkCenter,
      w * 0.12,
      Paint()..color = const Color(0xFF1B873F),
    );
    final check = Path()
      ..moveTo(checkCenter.dx - w * 0.055, checkCenter.dy + h * 0.01)
      ..lineTo(checkCenter.dx - w * 0.015, checkCenter.dy + h * 0.045)
      ..lineTo(checkCenter.dx + w * 0.055, checkCenter.dy - h * 0.045);
    canvas.drawPath(
      check,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Small accent sparkle above the envelope.
    canvas.drawCircle(
      Offset(w * 0.76, h * 0.18),
      w * 0.035,
      Paint()..color = accent.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(covariant _CheckInboxPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.muted != muted ||
      oldDelegate.ink != ink;
}

/// Verify OTP: horizontal blue key + white capsule badge containing three
/// asterisks.
class OtpIllustration extends StatelessWidget {
  const OtpIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OtpPainter(
        accent: _accent(context),
        muted: _muted(context),
        ink: _ink(context),
      ),
    );
  }
}

class _OtpPainter extends CustomPainter {
  const _OtpPainter({
    required this.accent,
    required this.muted,
    required this.ink,
  });

  final Color accent;
  final Color muted;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final blueStroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    // Horizontal key.
    final keyY = h * 0.5;
    final keyRingCenter = Offset(w * 0.14, keyY);
    canvas.drawCircle(keyRingCenter, h * 0.16, blueStroke);
    canvas.drawLine(Offset(w * 0.30, keyY), Offset(w * 0.52, keyY), blueStroke);
    canvas.drawLine(
      Offset(w * 0.44, keyY),
      Offset(w * 0.44, keyY + h * 0.10),
      blueStroke,
    );
    canvas.drawLine(
      Offset(w * 0.50, keyY),
      Offset(w * 0.50, keyY + h * 0.10),
      blueStroke,
    );

    // White capsule badge.
    final capsuleRect = Rect.fromLTWH(w * 0.50, h * 0.28, w * 0.46, h * 0.44);
    final capsule = RRect.fromRectAndRadius(
      capsuleRect,
      Radius.circular(capsuleRect.height / 2),
    );
    canvas.drawRRect(capsule, Paint()..color = Colors.white);
    canvas.drawRRect(
      capsule,
      Paint()
        ..color = muted.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    _drawAsterisks(
      canvas,
      center: capsuleRect.center,
      color: ink,
      spacing: capsuleRect.width * 0.22,
      fontSize: capsuleRect.height * 0.5,
      count: 3,
    );
  }

  @override
  bool shouldRepaint(covariant _OtpPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.muted != muted ||
      oldDelegate.ink != ink;
}

/// Create New Password: horizontal padlock; accent left block with three
/// asterisks; white right block with a dark keyhole + top shackle.
class LockIllustration extends StatelessWidget {
  const LockIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LockPainter(
        accent: _accent(context),
        muted: _muted(context),
        ink: _ink(context),
      ),
    );
  }
}

class _LockPainter extends CustomPainter {
  const _LockPainter({
    required this.accent,
    required this.muted,
    required this.ink,
  });

  final Color accent;
  final Color muted;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyLeft = w * 0.14;
    final bodyTop = h * 0.40;
    final bodyW = w * 0.72;
    final bodyH = h * 0.52;
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(bodyLeft, bodyTop, bodyW, bodyH),
      const Radius.circular(10),
    );

    // Top shackle.
    final shacklePaint = Paint()
      ..color = muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    final shackleRect = Rect.fromLTWH(
      bodyLeft + bodyW * 0.22,
      bodyTop - bodyH * 0.52,
      bodyW * 0.56,
      bodyH * 0.62,
    );
    canvas.drawArc(shackleRect, math.pi, math.pi, false, shacklePaint);
    canvas.drawLine(
      Offset(
        shackleRect.left,
        shackleRect.center.dy + shackleRect.height * 0.10,
      ),
      Offset(shackleRect.left, bodyTop + 2),
      shacklePaint,
    );
    canvas.drawLine(
      Offset(
        shackleRect.right,
        shackleRect.center.dy + shackleRect.height * 0.10,
      ),
      Offset(shackleRect.right, bodyTop + 2),
      shacklePaint,
    );

    // Two-part body: accent left, white right.
    canvas.save();
    canvas.clipRRect(bodyRect);
    canvas.drawRect(
      Rect.fromLTWH(bodyLeft, bodyTop, bodyW / 2, bodyH),
      Paint()..color = accent,
    );
    canvas.drawRect(
      Rect.fromLTWH(bodyLeft + bodyW / 2, bodyTop, bodyW / 2, bodyH),
      Paint()..color = Colors.white,
    );
    canvas.restore();
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = muted.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Three asterisks on accent left block.
    _drawAsterisks(
      canvas,
      center: Offset(bodyLeft + bodyW * 0.25, bodyTop + bodyH * 0.5),
      color: Colors.white,
      spacing: bodyW * 0.12,
      fontSize: bodyH * 0.32,
      count: 3,
    );

    // Dark keyhole on white right block.
    final keyholeCenter = Offset(
      bodyLeft + bodyW * 0.75,
      bodyTop + bodyH * 0.42,
    );
    canvas.drawCircle(keyholeCenter, bodyH * 0.10, Paint()..color = ink);
    final slit = Path()
      ..moveTo(keyholeCenter.dx - bodyH * 0.05, keyholeCenter.dy + bodyH * 0.02)
      ..lineTo(keyholeCenter.dx + bodyH * 0.05, keyholeCenter.dy + bodyH * 0.02)
      ..lineTo(
        keyholeCenter.dx + bodyH * 0.025,
        keyholeCenter.dy + bodyH * 0.24,
      )
      ..lineTo(
        keyholeCenter.dx - bodyH * 0.025,
        keyholeCenter.dy + bodyH * 0.24,
      )
      ..close();
    canvas.drawPath(slit, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(covariant _LockPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.muted != muted ||
      oldDelegate.ink != ink;
}

void _drawAsterisks(
  Canvas canvas, {
  required Offset center,
  required Color color,
  required double spacing,
  required double fontSize,
  int count = 3,
}) {
  final totalWidth = spacing * (count - 1);
  final startX = center.dx - totalWidth / 2;
  final painter = TextPainter(textDirection: TextDirection.ltr);
  for (var i = 0; i < count; i++) {
    painter.text = TextSpan(
      text: '*',
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        height: 1,
      ),
    );
    painter.layout();
    painter.paint(
      canvas,
      Offset(
        startX + i * spacing - painter.width / 2,
        center.dy - painter.height / 2,
      ),
    );
  }
}
