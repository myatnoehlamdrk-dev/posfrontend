import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/widgets/auth_flow_kit.dart';

/// The shop setup choice phase: exactly two friendly visual options.
///
/// No rendered copy inside either card. Option meaning is attached to assistive
/// technology with [Semantics]. One full-width pill submits whichever card is
/// selected and names the action — Create Shop or Link Shop. Colours and
/// playful vector art follow the generated two-choice reference; the reduced
/// height keeps it usable on small phones.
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
    this.loading = false,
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

  /// Whether the submitted choice is being processed; shown inside the button.
  final bool loading;

  String get _actionLabel {
    if (value == 'existing') return linkShopLabel;
    if (value == 'create') return createShopLabel;
    return continueLabel;
  }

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
        top: true,
        minimum: const EdgeInsets.only(top: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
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
                    semanticLabel: _actionLabel,
                    onTap: onContinue,
                    loading: loading,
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
  const _ContinueButton({
    required this.semanticLabel,
    required this.onTap,
    this.loading = false,
  });

  final String semanticLabel;
  final VoidCallback onTap;
  final bool loading;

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
    final tone = AuthFlowTone.of(context);
    return Semantics(
      button: true,
      enabled: !widget.loading,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _pressed && !widget.loading ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.loading ? tone.fill : null,
              gradient: widget.loading
                  ? null
                  : LinearGradient(
                      colors: [tone.buttonTop, tone.buttonBottom],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
              borderRadius: BorderRadius.circular(999),
              boxShadow: widget.loading
                  ? null
                  : [
                      BoxShadow(
                        color: tone.primary.withValues(alpha: 0.26),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: widget.loading ? null : widget.onTap,
                onTapDown: widget.loading ? null : (_) => _setPressed(true),
                onTapUp: widget.loading ? null : (_) => _setPressed(false),
                onTapCancel: widget.loading ? null : () => _setPressed(false),
                child: Center(
                  child: widget.loading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: tone.muted,
                            strokeWidth: 2.2,
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: ExcludeSemantics(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.semanticLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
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
const _warm = Color(0xFFFFD166);
const _linked = Color(0xFF1B873F);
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
    final whitePaint = Paint()..color = _white;
    final slatePaint = Paint()..color = _slate;
    final softPaint = Paint()..color = _soft;

    // Soft halo keeps the little house from floating in white space.
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.54),
      w * 0.44,
      Paint()..color = _accent.withValues(alpha: 0.055),
    );
    _drawConfetti(canvas, w, h);
    _drawSparkle(canvas, Offset(w * 0.10, h * 0.20), w * 0.042, _accentLight);
    _drawSparkle(canvas, Offset(w * 0.90, h * 0.72), w * 0.035, _white);
    _drawSparkle(canvas, Offset(w * 0.93, h * 0.56), w * 0.026, _accent);
    _drawSparkle(canvas, Offset(w * 0.08, h * 0.58), w * 0.025, _white);

    // A complete little shop house: roof, living-floor window, awning,
    // display window and door.
    _drawShopHouse(
      canvas,
      Rect.fromLTWH(w * 0.13, h * 0.22, w * 0.74, h * 0.62),
      bodyPaint: slatePaint,
      accentPaint: accentPaint,
      whitePaint: whitePaint,
      softPaint: softPaint,
    );

    // A plus badge marks this as a brand-new shop.
    final badgeCenter = Offset(w * 0.83, h * 0.19);
    final badgeRadius = w * 0.105;
    canvas.drawCircle(badgeCenter, badgeRadius, whitePaint);
    canvas.drawCircle(badgeCenter, badgeRadius * 0.84, accentPaint);
    _drawPlus(canvas, badgeCenter, badgeRadius * 0.98, whitePaint);

    // Ground shadow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.11, h * 0.845, w * 0.78, h * 0.03),
        Radius.circular(999),
      ),
      Paint()..color = _accent.withValues(alpha: 0.15),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LinkShopIllustration extends StatelessWidget {
  const _LinkShopIllustration();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _LinkShopPainter());
  }
}

class _LinkShopPainter extends CustomPainter {
  const _LinkShopPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final accentPaint = Paint()..color = _accent;
    final whitePaint = Paint()..color = _white;
    final slatePaint = Paint()..color = _slate;
    final softPaint = Paint()..color = _soft;

    canvas.drawCircle(
      Offset(w * 0.50, h * 0.54),
      w * 0.44,
      Paint()..color = _accent.withValues(alpha: 0.055),
    );
    _drawConfetti(canvas, w, h);
    _drawSparkle(canvas, Offset(w * 0.08, h * 0.18), w * 0.04, _accentLight);
    _drawSparkle(canvas, Offset(w * 0.94, h * 0.16), w * 0.032, _white);
    _drawSparkle(canvas, Offset(w * 0.10, h * 0.84), w * 0.028, _white);
    _drawSparkle(canvas, Offset(w * 0.92, h * 0.88), w * 0.03, _accentLight);

    // The existing shop house on the left.
    _drawShopHouse(
      canvas,
      Rect.fromLTWH(w * 0.03, h * 0.30, w * 0.43, h * 0.52),
      bodyPaint: slatePaint,
      accentPaint: accentPaint,
      whitePaint: whitePaint,
      softPaint: softPaint,
    );

    // Phone showing the same shop.
    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.64, h * 0.20, w * 0.27, h * 0.60),
      Radius.circular(w * 0.055),
    );
    canvas.drawRRect(phoneRect, whitePaint);
    canvas.drawRRect(
      phoneRect,
      Paint()
        ..color = _accentLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012,
    );
    final screen = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.665, h * 0.25, w * 0.22, h * 0.46),
      Radius.circular(w * 0.025),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_accentLight, _accent],
        ).createShader(screen.outerRect),
    );

    // Tiny shop-house glyph on the screen.
    final screenShop = Rect.fromLTWH(w * 0.705, h * 0.36, w * 0.14, h * 0.17);
    final glyphRoof = Path()
      ..moveTo(screenShop.left, screenShop.top + screenShop.height * 0.22)
      ..lineTo(screenShop.center.dx, screenShop.top)
      ..lineTo(screenShop.right, screenShop.top + screenShop.height * 0.22)
      ..close();
    canvas.drawPath(glyphRoof, whitePaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          screenShop.left + screenShop.width * 0.10,
          screenShop.top + screenShop.height * 0.22,
          screenShop.width * 0.80,
          screenShop.height * 0.78,
        ),
        Radius.circular(w * 0.012),
      ),
      whitePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        screenShop.left + screenShop.width * 0.54,
        screenShop.top + screenShop.height * 0.50,
        screenShop.width * 0.24,
        screenShop.height * 0.50,
      ),
      accentPaint,
    );

    // Speaker + home indicator.
    canvas.drawLine(
      Offset(w * 0.735, h * 0.225),
      Offset(w * 0.815, h * 0.225),
      Paint()
        ..color = _muted.withValues(alpha: 0.5)
        ..strokeWidth = w * 0.012
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(w * 0.735, h * 0.775),
      Offset(w * 0.815, h * 0.775),
      Paint()
        ..color = _muted.withValues(alpha: 0.5)
        ..strokeWidth = w * 0.012
        ..strokeCap = StrokeCap.round,
    );

    // Linked confirmation badge on the phone.
    final checkCenter = Offset(w * 0.855, h * 0.74);
    canvas.drawCircle(checkCenter, w * 0.05, whitePaint);
    canvas.drawCircle(checkCenter, w * 0.042, Paint()..color = _linked);
    final check = Path()
      ..moveTo(checkCenter.dx - w * 0.019, checkCenter.dy)
      ..lineTo(checkCenter.dx - w * 0.003, checkCenter.dy + w * 0.016)
      ..lineTo(checkCenter.dx + w * 0.022, checkCenter.dy - w * 0.017);
    canvas.drawPath(
      check,
      Paint()
        ..color = _white
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.013
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Ground shadows tie the scene together.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.03, h * 0.825, w * 0.43, h * 0.022),
        Radius.circular(999),
      ),
      Paint()..color = _accent.withValues(alpha: 0.13),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.65, h * 0.805, w * 0.25, h * 0.022),
        Radius.circular(999),
      ),
      Paint()..color = _accent.withValues(alpha: 0.13),
    );

    // Chain badge bridging the shop house and the phone.
    final linkCenter = Offset(w * 0.55, h * 0.55);
    canvas.drawCircle(
      linkCenter,
      w * 0.135,
      Paint()..color = _accent.withValues(alpha: 0.14),
    );
    canvas.drawCircle(linkCenter, w * 0.105, whitePaint);
    _drawChain(canvas, linkCenter, w * 0.155, accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Draws the same friendly shop house for both option cards: pitched roof,
/// upper window, striped awning, lit display window and a welcoming door.
void _drawShopHouse(
  Canvas canvas,
  Rect rect, {
  required Paint bodyPaint,
  required Paint accentPaint,
  required Paint whitePaint,
  required Paint softPaint,
}) {
  final left = rect.left;
  final top = rect.top;
  final w = rect.width;
  final h = rect.height;

  // Pitched roof.
  final roof = Path()
    ..moveTo(left, top + h * 0.26)
    ..lineTo(left + w * 0.50, top)
    ..lineTo(left + w, top + h * 0.26)
    ..close();
  canvas.drawPath(roof, accentPaint);
  canvas.drawPath(
    roof,
    Paint()
      ..color = _white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.012
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.drawLine(
    Offset(left + w * 0.015, top + h * 0.255),
    Offset(left + w * 0.985, top + h * 0.255),
    Paint()
      ..color = _white.withValues(alpha: 0.65)
      ..strokeWidth = w * 0.022
      ..strokeCap = StrokeCap.round,
  );

  // Main facade.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.07, top + h * 0.21, w * 0.86, h * 0.79),
      Radius.circular(w * 0.035),
    ),
    bodyPaint,
  );

  // Upper-floor window.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.37, top + h * 0.27, w * 0.26, h * 0.12),
      Radius.circular(w * 0.018),
    ),
    whitePaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.39, top + h * 0.285, w * 0.22, h * 0.09),
      Radius.circular(w * 0.012),
    ),
    softPaint,
  );
  canvas.drawLine(
    Offset(left + w * 0.50, top + h * 0.285),
    Offset(left + w * 0.50, top + h * 0.375),
    Paint()
      ..color = _white
      ..strokeWidth = w * 0.012,
  );

  // Striped awning.
  final awningRect = Rect.fromLTWH(
    left - w * 0.04,
    top + h * 0.40,
    w * 1.08,
    h * 0.12,
  );
  final awning = RRect.fromRectAndRadius(
    awningRect,
    Radius.circular(w * 0.025),
  );
  canvas.drawRRect(awning, accentPaint);
  canvas.save();
  canvas.clipRRect(awning);
  const stripes = 6;
  final stripeWidth = awningRect.width / stripes;
  for (var i = 0; i < stripes; i += 2) {
    canvas.drawRect(
      Rect.fromLTWH(
        awningRect.left + i * stripeWidth,
        awningRect.top,
        stripeWidth,
        awningRect.height,
      ),
      whitePaint,
    );
  }
  canvas.restore();
  for (var i = 0; i < stripes; i++) {
    final cx = awningRect.left + (i + 0.5) * stripeWidth;
    canvas.drawCircle(
      Offset(cx, awningRect.bottom - w * 0.002),
      stripeWidth * 0.28,
      i.isEven ? whitePaint : accentPaint,
    );
  }

  // Display window with a warm interior.
  final display = RRect.fromRectAndRadius(
    Rect.fromLTWH(left + w * 0.16, top + h * 0.58, w * 0.30, h * 0.20),
    Radius.circular(w * 0.018),
  );
  canvas.drawRRect(display, whitePaint);
  final glass = Rect.fromLTWH(
    left + w * 0.18,
    top + h * 0.595,
    w * 0.26,
    h * 0.17,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(glass, Radius.circular(w * 0.012)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF3C4), _warm],
      ).createShader(glass),
  );
  // A small product silhouette on the shelf.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.27, top + h * 0.635, w * 0.055, h * 0.105),
      Radius.circular(w * 0.012),
    ),
    accentPaint,
  );
  canvas.drawCircle(
    Offset(left + w * 0.2975, top + h * 0.635),
    w * 0.028,
    accentPaint,
  );

  // Door.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.56, top + h * 0.55, w * 0.28, h * 0.45),
      Radius.circular(w * 0.025),
    ),
    accentPaint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.59, top + h * 0.60, w * 0.22, h * 0.20),
      Radius.circular(w * 0.012),
    ),
    Paint()..color = _white.withValues(alpha: 0.90),
  );
  canvas.drawCircle(
    Offset(left + w * 0.795, top + h * 0.775),
    w * 0.014,
    whitePaint,
  );
  // Threshold.
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left + w * 0.53, top + h * 0.985, w * 0.34, h * 0.035),
      Radius.circular(w * 0.012),
    ),
    whitePaint,
  );
}

/// Two interlocking capsule outlines, drawn as a single chain link badge.
void _drawChain(Canvas canvas, Offset center, double length, Paint paint) {
  final linkWidth = length * 0.62;
  final linkHeight = length * 0.42;
  final stroke = Paint()
    ..color = paint.color
    ..style = PaintingStyle.stroke
    ..strokeWidth = length * 0.18
    ..strokeCap = StrokeCap.round;
  final halo = Paint()
    ..color = _white
    ..style = PaintingStyle.stroke
    ..strokeWidth = length * 0.30
    ..strokeCap = StrokeCap.round;

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(-math.pi / 4);
  final left = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: Offset(-length * 0.24, 0),
      width: linkWidth,
      height: linkHeight,
    ),
    Radius.circular(linkHeight / 2),
  );
  final right = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: Offset(length * 0.24, 0),
      width: linkWidth,
      height: linkHeight,
    ),
    Radius.circular(linkHeight / 2),
  );
  canvas.drawRRect(left, halo);
  canvas.drawRRect(right, halo);
  canvas.drawRRect(left, stroke);
  // Fill the leading link so it visibly passes over the other one.
  canvas.drawRRect(right, Paint()..color = _white);
  canvas.drawRRect(right, stroke);
  canvas.restore();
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
