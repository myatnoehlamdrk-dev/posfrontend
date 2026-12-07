import 'dart:async';

import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

/// Wraps a figure that may be abbreviated (`MMK 3.5M`) or clipped
/// (`MMK 3,500…`) so the full, exact value can still be read.
///
/// Hovering with a mouse shows the exact figure in a floating card at the
/// centre of the screen; clicking or tapping opens the same figure in a centred
/// dialog. This is the read-the-whole-number affordance [PriceText] gives a
/// till, extended to the finance cards whose figures are shortened or cut off
/// by a narrow grid.
class ExactValueReveal extends StatefulWidget {
  final Widget child;

  /// The full, unabbreviated value to show, e.g. `MMK 3,500,000`.
  final String exact;

  /// What the figure is, shown above it so the popup still makes sense on its
  /// own (for example `Monthly revenue`).
  final String? label;

  const ExactValueReveal({
    super.key,
    required this.child,
    required this.exact,
    this.label,
  });

  @override
  State<ExactValueReveal> createState() => _ExactValueRevealState();
}

class _ExactValueRevealState extends State<ExactValueReveal> {
  OverlayEntry? _overlay;
  Timer? _showTimer;

  @override
  void didUpdateWidget(ExactValueReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exact != widget.exact || oldWidget.label != widget.label) {
      _overlay?.markNeedsBuild();
    }
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _showTimer?.cancel();
    _showTimer = null;
    _overlay?.remove();
    _overlay = null;
  }

  /// A short wait keeps a cursor crossing the grid from flashing a card at the
  /// centre of the screen for every figure it passes over.
  void _scheduleOverlay() {
    if (!mounted || _overlay != null) return;
    _showTimer?.cancel();
    _showTimer = Timer(const Duration(milliseconds: 350), _showOverlay);
  }

  void _showOverlay() {
    if (!mounted || _overlay != null) return;
    final p = context.palette;
    final theme = Theme.of(context);
    final exactStyle = (theme.textTheme.titleLarge ?? const TextStyle())
        .copyWith(fontWeight: FontWeight.w700, color: p.textPrimary);
    final labelStyle = (theme.textTheme.labelMedium ?? const TextStyle())
        .copyWith(fontWeight: FontWeight.w600, color: p.textSecondary);

    _overlay = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: Center(
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 340),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 30,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.label != null) ...[
                      Text(
                        widget.label!,
                        textAlign: TextAlign.center,
                        style: labelStyle,
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      widget.exact,
                      textAlign: TextAlign.center,
                      style: exactStyle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_overlay!);
  }

  Future<void> _showDialog() async {
    _removeOverlay();
    final p = context.palette;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: widget.label == null
            ? null
            : Text(
                widget.label!,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textSecondary),
              ),
        content: SelectableText(
          widget.exact,
          textAlign: TextAlign.center,
          style: Theme.of(dialogContext).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      value: widget.exact,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _scheduleOverlay(),
        onExit: (_) => _removeOverlay(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _showDialog,
          child: widget.child,
        ),
      ),
    );
  }
}
