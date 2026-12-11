import 'dart:async';

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';

/// Full-screen success beat after a registered user verifies their email.
///
/// It confirms that the account already exists. Linked-shop registrations that
/// still need approval say so explicitly; created-shop registrations simply say
/// who created the account. Tapping anywhere skips the wait. One-shot animation
/// only; no indefinite spinners.
class AccountVerifiedTransition extends StatefulWidget {
  const AccountVerifiedTransition({
    super.key,
    required this.onFinished,
    this.pendingApproval = false,
    this.name = '',
  });

  /// Called when the animation finishes or the user taps to skip.
  final VoidCallback onFinished;

  /// Whether a linked shop must approve this account.
  final bool pendingApproval;

  /// The registered person's name, shown when no approval is pending.
  final String name;

  @override
  State<AccountVerifiedTransition> createState() =>
      _AccountVerifiedTransitionState();
}

class _AccountVerifiedTransitionState extends State<AccountVerifiedTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _advanceTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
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

    final displayName = widget.name.trim();
    final title = widget.pendingApproval
        ? t('Account created')
        : displayName.isEmpty
        ? t('Account created')
        : '${t('You are created')} $displayName';
    final subtitle = t('Waiting for shop owner approval.');
    final message = t(
      'Your account has been created. The shop owner needs to approve your request before you can sign in.',
    );

    final iconScale = _interval(0, 0.45, curve: Curves.easeOutBack);
    final checkScale = _interval(0.25, 0.58, curve: Curves.elasticOut);
    final titleOpacity = _interval(0.25, 0.60);
    final titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(_interval(0.25, 0.60));
    final messageOpacity = _interval(0.42, 0.78);
    final progress = _interval(0.55, 1);
    final ring = _interval(0, 0.62);

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Semantics(
        button: true,
        label: widget.pendingApproval
            ? t('Account created. Waiting for approval.')
            : title,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 190,
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Opacity(
                            opacity: (1 - ring.value).clamp(0.0, 1.0) * 0.35,
                            child: Transform.scale(
                              scale: 0.62 + ring.value * 0.85,
                              child: Container(
                                width: 190,
                                height: 190,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: scheme.primary,
                                    width: 1.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ScaleTransition(
                            scale: iconScale,
                            child: Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: scheme.primary,
                                boxShadow: [
                                  BoxShadow(
                                    color: scheme.primary.withValues(
                                      alpha: 0.28,
                                    ),
                                    blurRadius: 28,
                                    offset: const Offset(0, 14),
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 52,
                                color: scheme.onPrimary,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 24,
                            bottom: 24,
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
                    const SizedBox(height: 28),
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
                    if (widget.pendingApproval) ...[
                      const SizedBox(height: 10),
                      FadeTransition(
                        opacity: messageOpacity,
                        child: Column(
                          children: [
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 330),
                              child: Text(
                                message,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 14,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 30),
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
