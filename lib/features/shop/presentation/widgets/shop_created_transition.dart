import 'dart:async';

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';

/// Full-screen success beat between choosing a shop and registering the
/// account that owns or uses it.
///
/// The shop wizard used to jump straight into the registration form, which made
/// it feel like the shop had not been saved. This screen states explicitly that
/// the shop exists or was linked, then hands the user to registration on its
/// own. Tapping anywhere skips the wait.
class ShopCreatedTransition extends StatefulWidget {
  const ShopCreatedTransition({
    super.key,
    required this.onFinished,
    this.existingShop = false,
  });

  /// Called after the animation finishes, or immediately when the user taps.
  final VoidCallback onFinished;

  /// Whether the user linked an existing shop instead of creating a new one.
  final bool existingShop;

  @override
  State<ShopCreatedTransition> createState() => _ShopCreatedTransitionState();
}

class _ShopCreatedTransitionState extends State<ShopCreatedTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _advanceTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
    _advanceTimer = Timer(const Duration(milliseconds: 2300), _finish);
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    _advanceTimer?.cancel();
    widget.onFinished();
  }

  Animation<double> _interval(
    double begin,
    double end, {
    Curve curve = Curves.easeOutCubic,
  }) {
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: curve),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = context.l10n.t;

    final title = widget.existingShop ? t('Shop linked') : t('Shop created');
    final subtitle = widget.existingShop
        ? t('Now register your account to access this shop.')
        : t('Now register your account so you can start selling.');
    final semanticsLabel = widget.existingShop
        ? t('Shop linked. Tap to continue to registration.')
        : t('Shop created. Tap to continue to registration.');
    final badgeIcon = widget.existingShop
        ? Icons.link_rounded
        : Icons.storefront_rounded;

    final badgeScale = _interval(0, 0.45, curve: Curves.easeOutBack);
    final checkScale = _interval(0.30, 0.64, curve: Curves.elasticOut);
    final titleOpacity = _interval(0.28, 0.62);
    final titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(_interval(0.28, 0.62));
    final subtitleOpacity = _interval(0.44, 0.76);
    final progress = _interval(0.55, 1);
    final firstRing = _interval(0, 0.55);
    final secondRing = _interval(0.14, 0.70);

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Semantics(
        button: true,
        label: semanticsLabel,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.25),
                      radius: 0.9,
                      colors: [
                        scheme.primary.withValues(alpha: 0.10),
                        scheme.surface,
                      ],
                    ),
                  ),
                ),
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 196,
                          height: 196,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              _Ring(
                                color: scheme.primary,
                                progress: firstRing.value,
                                startScale: 0.62,
                                endScale: 1.22,
                              ),
                              _Ring(
                                color: scheme.primary,
                                progress: secondRing.value,
                                startScale: 0.70,
                                endScale: 1.02,
                              ),
                              ScaleTransition(
                                scale: badgeScale,
                                child: Container(
                                  width: 116,
                                  height: 116,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: AlignmentDirectional.topStart,
                                      end: AlignmentDirectional.bottomEnd,
                                      colors: [
                                        scheme.primary,
                                        Color.lerp(
                                              scheme.primary,
                                              Colors.black,
                                              0.22,
                                            ) ??
                                            scheme.primary,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: scheme.primary.withValues(
                                          alpha: 0.30,
                                        ),
                                        blurRadius: 28,
                                        offset: const Offset(0, 14),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    badgeIcon,
                                    size: 54,
                                    color: scheme.onPrimary,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 26,
                                bottom: 28,
                                child: ScaleTransition(
                                  scale: checkScale,
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1B873F),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: scheme.surface,
                                        width: 4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.16,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      size: 24,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 30),
                        FadeTransition(
                          opacity: titleOpacity,
                          child: SlideTransition(
                            position: titleSlide,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        FadeTransition(
                          opacity: subtitleOpacity,
                          child: Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: 146,
                          child: AnimatedBuilder(
                            animation: progress,
                            builder: (context, _) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: progress.value,
                                  minHeight: 4,
                                  backgroundColor: scheme.primary.withValues(
                                    alpha: 0.14,
                                  ),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    scheme.primary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        FadeTransition(
                          opacity: subtitleOpacity,
                          child: Text(
                            t('Taking you to registration…'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.72,
                              ),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A soft ring that grows outward once behind the shop badge.
class _Ring extends StatelessWidget {
  const _Ring({
    required this.color,
    required this.progress,
    required this.startScale,
    required this.endScale,
  });

  final Color color;
  final double progress;
  final double startScale;
  final double endScale;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: (1 - progress).clamp(0.0, 1.0) * 0.38,
      child: Transform.scale(
        scale: startScale + (endScale - startScale) * progress,
        child: Container(
          width: 196,
          height: 196,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.6),
          ),
        ),
      ),
    );
  }
}
