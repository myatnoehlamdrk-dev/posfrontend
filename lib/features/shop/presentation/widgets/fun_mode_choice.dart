import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';

/// The shop setup choice phase: exactly two friendly visual options.
///
/// No rendered copy inside either card or button. Option meaning is attached to
/// assistive technology with [Semantics]. One full-width arrow commits whichever
/// card is selected. Colours and playful vector art follow the generated
/// two-choice reference; the reduced height keeps it usable on small phones.
class ShopFunModeChoice extends StatelessWidget {
  const ShopFunModeChoice({
    super.key,
    required this.value,
    required this.onModeChanged,
    required this.onContinue,
    required this.onBack,
    required this.createShopLabel,
    required this.linkShopLabel,
    required this.continueLabel,
    required this.backLabel,
  });

  /// `create` or `existing`.
  final String value;
  final ValueChanged<String> onModeChanged;
  final VoidCallback onContinue;
  final VoidCallback onBack;
  final String createShopLabel;
  final String linkShopLabel;
  final String continueLabel;
  final String backLabel;

  static const cardBg = Color(0xFFFFFFFF);
  static const accent = Color(0xFF2B76E6);
  static const accentLight = Color(0xFF5B9BFF);
  static const muted = Color(0xFF8C929A);

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return Scaffold(
      backgroundColor: tone.page,
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _ModeBackButton(tooltip: backLabel, onTap: onBack),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            child: ExcludeSemantics(
                              key: ValueKey(value),
                              child: Text(
                                value == 'create'
                                    ? createShopLabel
                                    : linkShopLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tone.primary,
                                  fontFamily: 'Nunito',
                                  fontFamilyFallback: const [
                                    'NotoSansMyanmar',
                                    'NotoSansThai',
                                  ],
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: SizedBox(
                            width: double.infinity,
                            height: 240,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 520),
                              curve: Curves.easeOutCubic,
                              builder: (context, t, child) {
                                return Opacity(
                                  opacity: t,
                                  child: Transform.translate(
                                    offset: Offset(0, 12 * (1 - t)),
                                    child: Transform.scale(
                                      scale: 0.98 + 0.02 * t,
                                      child: child,
                                    ),
                                  ),
                                );
                              },
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _FunnableOptionCard(
                                      kind: _FunnableOptionKind.createShop,
                                      selected: value == 'create',
                                      semanticLabel: createShopLabel,
                                      onTap: () => onModeChanged('create'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _FunnableOptionCard(
                                      kind: _FunnableOptionKind.linkShop,
                                      selected: value == 'existing',
                                      semanticLabel: linkShopLabel,
                                      onTap: () => onModeChanged('existing'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _ContinueButton(
                    semanticLabel: continueLabel,
                    onTap: onContinue,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeBackButton extends StatelessWidget {
  const _ModeBackButton({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = AuthFlowTone.of(context);
    return SizedBox(
      width: 44,
      height: 44,
      child: Material(
        color: tone.fill,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Semantics(
            button: true,
            label: tooltip,
            child: Icon(Icons.chevron_left_rounded, color: tone.ink, size: 25),
          ),
        ),
      ),
    );
  }
}

enum _FunnableOptionKind { createShop, linkShop }

class _FunnableOptionCard extends StatefulWidget {
  const _FunnableOptionCard({
    required this.kind,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final _FunnableOptionKind kind;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  State<_FunnableOptionCard> createState() => _FunnableOptionCardState();
}

class _FunnableOptionCardState extends State<_FunnableOptionCard> {
  static const _motion = Duration(milliseconds: 240);

  bool _pressed = false;
  bool _hovered = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  void _setHovered(bool value) {
    if (_hovered == value || !mounted) return;
    setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final active = _pressed || _hovered;
    final emphasized = selected || active;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) {
          _setHovered(false);
          _setPressed(false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.96 : (emphasized ? 1.018 : 1.0),
            duration: _pressed ? const Duration(milliseconds: 90) : _motion,
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: _motion,
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints.expand(),
              padding: const EdgeInsets.all(14),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: ShopFunModeChoice.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: ShopFunModeChoice.accent.withValues(
                    alpha: selected ? 0.78 : (active ? 0.48 : 0.22),
                  ),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: ShopFunModeChoice.accent.withValues(
                      alpha: emphasized ? 0.24 : 0.12,
                    ),
                    blurRadius: emphasized ? 24 : 16,
                    spreadRadius: emphasized ? -4 : -8,
                    offset: Offset(0, emphasized ? 12 : 8),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 100,
                          height: 100,
                          child: widget.kind == _FunnableOptionKind.createShop
                              ? const _CreateShopIllustration()
                              : const _LinkShopIllustration(),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: AnimatedSwitcher(
                      duration: _motion,
                      child: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        key: ValueKey(selected),
                        size: 20,
                        color: selected
                            ? ShopFunModeChoice.accent
                            : ShopFunModeChoice.muted.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContinueButton extends StatefulWidget {
  const _ContinueButton({required this.semanticLabel, required this.onTap});

  final String semanticLabel;
  final VoidCallback onTap;

  @override
  State<_ContinueButton> createState() => _ContinueButtonState();
}

class _ContinueButtonState extends State<_ContinueButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ShopFunModeChoice.accent,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: ShopFunModeChoice.accent.withValues(alpha: 0.32),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: widget.onTap,
                onTapDown: (_) => _setPressed(true),
                onTapUp: (_) => _setPressed(false),
                onTapCancel: () => _setPressed(false),
                child: const Center(
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Playful vector art. No lettering anywhere inside the illustrations.
// ---------------------------------------------------------------------------

const _white = Colors.white;
const _accent = ShopFunModeChoice.accent;
const _accentLight = ShopFunModeChoice.accentLight;
const _muted = ShopFunModeChoice.muted;
const _slate = Color(0xFF30343A);
const _soft = Color(0xFFF4F0FF);
const _confetti = [
  _accent,
  _white,
  _accentLight,
  Color(0xFFFFD166),
  Color(0xFFFF6B8A),
];

class _CreateShopIllustration extends StatelessWidget {
  const _CreateShopIllustration();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _CreateShopPainter());
  }
}

class _CreateShopPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final accentPaint = Paint()..color = _accent;
    final accentLightPaint = Paint()..color = _accentLight;
    final whitePaint = Paint()..color = _white;
    final slatePaint = Paint()..color = _slate;
    final softPaint = Paint()..color = _soft;
    final mutedPaint = Paint()..color = _muted;

    _drawPlus(canvas, Offset(w * 0.07, h * 0.78), w * 0.055, accentPaint);
    _drawPlus(canvas, Offset(w * 0.16, h * 0.88), w * 0.038, whitePaint);
    _drawBlock(
      canvas,
      Offset(w * 0.07, h * 0.58),
      w * 0.11,
      h * 0.09,
      accentLightPaint,
    );
    _drawBlock(
      canvas,
      Offset(w * 0.14, h * 0.52),
      w * 0.09,
      h * 0.075,
      whitePaint,
    );
    _drawSparkle(canvas, Offset(w * 0.92, h * 0.12), w * 0.055, _accentLight);
    _drawSparkle(canvas, Offset(w * 0.84, h * 0.72), w * 0.04, _white);
    _drawSparkle(canvas, Offset(w * 0.28, h * 0.14), w * 0.032, _white);
    _drawSparkle(canvas, Offset(w * 0.63, h * 0.08), w * 0.028, _accentLight);
    _drawConfetti(canvas, w, h);

    final shopW = w * 0.42;
    final shopH = h * 0.34;
    final shopX = (w - shopW) / 2 + w * 0.03;
    final shopY = h * 0.42;

    // Colorful toy/surprise pop around the storefront.
    _drawSparkle(
      canvas,
      Offset(shopX - w * 0.03, shopY + shopH * 0.22),
      w * 0.04,
      _accentLight,
    );
    _drawSparkle(
      canvas,
      Offset(shopX + shopW + w * 0.02, shopY + shopH * 0.12),
      w * 0.038,
      _white,
    );
    _drawSparkle(
      canvas,
      Offset(shopX + shopW * 0.50, shopY - h * 0.17),
      w * 0.045,
      _accent,
    );

    // Chimney + puff.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          shopX + shopW * 0.64,
          shopY - h * 0.12,
          w * 0.055,
          h * 0.14,
        ),
        const Radius.circular(3),
      ),
      whitePaint,
    );
    canvas.drawCircle(
      Offset(shopX + shopW * 0.67, shopY - h * 0.15),
      w * 0.025,
      Paint()..color = _white.withValues(alpha: 0.55),
    );

    // Striped awning.
    final awningRect = Rect.fromLTWH(
      shopX - shopW * 0.06,
      shopY - h * 0.075,
      shopW * 1.12,
      h * 0.105,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(awningRect, const Radius.circular(7)),
      accentPaint,
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(awningRect, const Radius.circular(7)),
    );
    const stripeCount = 7;
    final stripeW = awningRect.width / stripeCount;
    for (var i = 0; i < stripeCount; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(
          awningRect.left + i * stripeW,
          awningRect.top,
          stripeW,
          awningRect.height,
        ),
        whitePaint,
      );
    }
    canvas.restore();

    for (var i = 0; i < stripeCount; i++) {
      final cx = awningRect.left + (i + 0.5) * stripeW;
      canvas.drawCircle(
        Offset(cx, awningRect.bottom - 1),
        stripeW * 0.24,
        i.isEven ? whitePaint : accentPaint,
      );
    }

    // Storefront + open welcome door + window.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(shopX, shopY, shopW, shopH),
        const Radius.circular(8),
      ),
      slatePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        shopX + shopW * 0.08,
        shopY + shopH * 0.16,
        shopW * 0.20,
        shopW * 0.20,
      ),
      softPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          shopX + shopW * 0.36,
          shopY + shopH * 0.30,
          shopW * 0.28,
          shopH * 0.70,
        ),
        const Radius.circular(5),
      ),
      accentPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          shopX + shopW * 0.40,
          shopY + shopH * 0.36,
          shopW * 0.20,
          shopH * 0.58,
        ),
        const Radius.circular(4),
      ),
      softPaint,
    );
    canvas.drawCircle(
      Offset(shopX + shopW * 0.57, shopY + shopH * 0.63),
      w * 0.012,
      accentPaint,
    );

    // Cute hammer.
    final hammerStroke = Paint()
      ..color = _muted.withValues(alpha: 0.9)
      ..strokeWidth = w * 0.025
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.15, h * 0.34),
      Offset(w * 0.24, h * 0.24),
      hammerStroke,
    );
    canvas.save();
    canvas.translate(w * 0.13, h * 0.38);
    canvas.rotate(-math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w * 0.085, h * 0.045),
        const Radius.circular(3),
      ),
      mutedPaint,
    );
    canvas.restore();

    // Paint roller + bright blue swoosh.
    final rollerX = w * 0.80;
    final rollerY = h * 0.30;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(rollerX, rollerY, w * 0.105, h * 0.055),
        const Radius.circular(4),
      ),
      whitePaint,
    );
    canvas.drawLine(
      Offset(rollerX + w * 0.05, rollerY + h * 0.055),
      Offset(rollerX + w * 0.05, rollerY + h * 0.12),
      Paint()
        ..color = _muted
        ..strokeWidth = w * 0.018
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(rollerX + w * 0.05, rollerY + h * 0.14),
      w * 0.025,
      accentPaint,
    );
    final swoosh = Path()
      ..moveTo(rollerX - w * 0.02, rollerY + h * 0.18)
      ..cubicTo(
        rollerX + w * 0.09,
        rollerY + h * 0.20,
        rollerX + w * 0.02,
        rollerY + h * 0.25,
        rollerX + w * 0.12,
        rollerY + h * 0.28,
      );
    canvas.drawPath(
      swoosh,
      Paint()
        ..color = _accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round,
    );

    // Playful motion squiggle.
    final squiggle = Path();
    for (var i = 0; i <= 12; i++) {
      final t = i / 12;
      final p = Offset(
        w * (0.72 + t * 0.18),
        h * (0.88 + math.sin(t * math.pi * 3) * 0.025),
      );
      if (i == 0) {
        squiggle.moveTo(p.dx, p.dy);
      } else {
        squiggle.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      squiggle,
      Paint()
        ..color = _accentLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round,
    );

    // Tiny trowel.
    canvas.save();
    canvas.translate(w * 0.22, h * 0.88);
    canvas.rotate(math.pi / 5);
    final trowel = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.07, -h * 0.02)
      ..lineTo(w * 0.055, h * 0.06)
      ..close();
    canvas.drawPath(trowel, accentLightPaint);
    canvas.drawLine(
      Offset(-w * 0.025, h * 0.02),
      Offset(0, 0),
      Paint()
        ..color = _muted
        ..strokeWidth = w * 0.02
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LinkShopIllustration extends StatelessWidget {
  const _LinkShopIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _LinkShopPainter())),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Crisp white under-glow + electric-blue chain, layered to
                // read as cheerful interlocking links on a small phone.
                Transform.translate(
                  offset: const Offset(-3, -3),
                  child: const Icon(
                    Icons.link_rounded,
                    size: 56,
                    color: _white,
                  ),
                ),
                const Icon(
                  Icons.link_rounded,
                  size: 50,
                  color: _accent,
                  shadows: [
                    Shadow(color: _accentLight, blurRadius: 14),
                    Shadow(color: _white, blurRadius: 3),
                  ],
                ),
                const Positioned(
                  left: -8,
                  bottom: -5,
                  child: Icon(
                    Icons.extension_rounded,
                    size: 13,
                    color: _accentLight,
                  ),
                ),
                const Positioned(
                  right: -8,
                  top: -5,
                  child: Icon(Icons.cable_rounded, size: 13, color: _white),
                ),
                const Positioned(
                  left: 12,
                  top: -11,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 8,
                    color: _white,
                  ),
                ),
                const Positioned(
                  right: 12,
                  bottom: -10,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 8,
                    color: _accentLight,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LinkShopPainter extends CustomPainter {
  const _LinkShopPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final accentPaint = Paint()..color = _accent;
    final accentLightPaint = Paint()..color = _accentLight;
    final whitePaint = Paint()..color = _white;

    _drawSparkle(canvas, Offset(w * 0.08, h * 0.12), w * 0.05, _accentLight);
    _drawSparkle(canvas, Offset(w * 0.92, h * 0.20), w * 0.045, _white);
    _drawSparkle(canvas, Offset(w * 0.12, h * 0.78), w * 0.035, _white);
    _drawSparkle(canvas, Offset(w * 0.90, h * 0.82), w * 0.04, _accentLight);
    _drawSparkle(canvas, Offset(w * 0.50, h * 0.06), w * 0.03, _white);
    _drawConfetti(canvas, w, h);

    // Connection arcs + floating speed/connection lines.
    final arcPaint = Paint()
      ..color = _accent.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.018
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromLTWH(w * 0.20, h * 0.24, w * 0.60, h * 0.52),
      -math.pi * 0.82,
      math.pi * 0.38,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(w * 0.20, h * 0.24, w * 0.60, h * 0.52),
      math.pi * 0.08,
      math.pi * 0.38,
      false,
      arcPaint,
    );
    for (var i = 0; i < 3; i++) {
      final y = h * (0.42 + i * 0.09);
      canvas.drawLine(
        Offset(w * 0.43, y),
        Offset(w * 0.48, y),
        Paint()
          ..color = _accentLight.withValues(alpha: 0.8)
          ..strokeWidth = w * 0.018
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(w * 0.52, y),
        Offset(w * 0.57, y),
        Paint()
          ..color = _white.withValues(alpha: 0.7)
          ..strokeWidth = w * 0.018
          ..strokeCap = StrokeCap.round,
      );
    }

    // Puzzle-piece magnetism + plug/cable hints.
    canvas.drawCircle(Offset(w * 0.25, h * 0.72), w * 0.025, accentLightPaint);
    canvas.drawCircle(Offset(w * 0.74, h * 0.30), w * 0.025, whitePaint);
    canvas.drawLine(
      Offset(w * 0.08, h * 0.90),
      Offset(w * 0.24, h * 0.74),
      Paint()
        ..color = _accent
        ..strokeWidth = w * 0.025
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(w * 0.08, h * 0.90),
      Offset(w * 0.12, h * 0.82),
      Paint()
        ..color = _white
        ..strokeWidth = w * 0.018
        ..strokeCap = StrokeCap.round,
    );

    _drawMiniStore(canvas, Offset(w * 0.03, h * 0.40), w * 0.30, h * 0.30);

    // Smartphone on the right.
    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.70, h * 0.16, w * 0.25, h * 0.62),
      const Radius.circular(8),
    );
    canvas.drawRRect(phoneRect, whitePaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.725, h * 0.215, w * 0.20, h * 0.47),
        const Radius.circular(4),
      ),
      accentPaint,
    );
    canvas.drawLine(
      Offset(w * 0.79, h * 0.19),
      Offset(w * 0.86, h * 0.19),
      Paint()
        ..color = _muted.withValues(alpha: 0.55)
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(w * 0.825, h * 0.735),
      w * 0.015,
      Paint()..color = _muted.withValues(alpha: 0.6),
    );
    canvas.drawCircle(Offset(w * 0.80, h * 0.43), w * 0.025, whitePaint);
    canvas.drawLine(
      Offset(w * 0.82, h * 0.43),
      Offset(w * 0.86, h * 0.39),
      Paint()
        ..color = _white
        ..strokeWidth = w * 0.012
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawMiniStore(Canvas canvas, Offset origin, double w, double h) {
    final accentPaint = Paint()..color = _accent;
    final whitePaint = Paint()..color = _white;
    final slatePaint = Paint()..color = _slate;

    final shopX = origin.dx;
    final shopY = origin.dy;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(shopX + w * 0.04, shopY + h * 0.28, w * 0.78, h * 0.62),
        const Radius.circular(5),
      ),
      slatePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(shopX, shopY + h * 0.16, w * 0.86, h * 0.16),
        const Radius.circular(4),
      ),
      accentPaint,
    );
    final stripe = w * 0.14;
    for (var i = 0; i < 3; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(shopX + i * stripe, shopY + h * 0.16, stripe, h * 0.16),
        whitePaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(shopX + w * 0.34, shopY + h * 0.55, w * 0.22, h * 0.35),
        const Radius.circular(3),
      ),
      accentPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(shopX + w * 0.52, shopY - h * 0.06, w * 0.08, h * 0.22),
      whitePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

void _drawConfetti(Canvas canvas, double w, double h) {
  final spots = [
    Offset(w * 0.06, h * 0.22),
    Offset(w * 0.22, h * 0.05),
    Offset(w * 0.45, h * 0.95),
    Offset(w * 0.73, h * 0.94),
    Offset(w * 0.96, h * 0.52),
    Offset(w * 0.88, h * 0.06),
    Offset(w * 0.54, h * 0.18),
  ];
  for (var i = 0; i < spots.length; i++) {
    final paint = Paint()..color = _confetti[i % _confetti.length];
    final p = spots[i];
    if (i.isEven) {
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(i * 0.45);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: w * 0.035,
          height: h * 0.018,
        ),
        paint,
      );
      canvas.restore();
    } else {
      canvas.drawCircle(p, w * 0.018, paint);
    }
  }
}

void _drawPlus(Canvas canvas, Offset center, double size, Paint paint) {
  final stroke = Paint()
    ..color = paint.color
    ..strokeWidth = size * 0.28
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(
    Offset(center.dx - size / 2, center.dy),
    Offset(center.dx + size / 2, center.dy),
    stroke,
  );
  canvas.drawLine(
    Offset(center.dx, center.dy - size / 2),
    Offset(center.dx, center.dy + size / 2),
    stroke,
  );
}

void _drawBlock(
  Canvas canvas,
  Offset origin,
  double width,
  double height,
  Paint paint,
) {
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(origin.dx, origin.dy, width, height),
      const Radius.circular(3),
    ),
    paint,
  );
  _drawPlus(
    canvas,
    Offset(origin.dx + width / 2, origin.dy + height / 2),
    height * 0.45,
    Paint()..color = _white,
  );
}

void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
  const points = 8;
  final inner = radius * 0.24;
  final path = Path();
  for (var i = 0; i < points; i++) {
    final angle = -math.pi / 2 + i * math.pi / (points / 2);
    final r = i.isEven ? radius : inner;
    final p = Offset(
      center.dx + math.cos(angle) * r,
      center.dy + math.sin(angle) * r,
    );
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  path.close();
  canvas.drawPath(path, Paint()..color = color);
}
