import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

import '../operation_fee/operation_fee_style.dart';

/// One toolbar chip used by the Finance tabs.
///
/// The month selector, the Insights link and the Operation Fee download action
/// all render through this widget so they share one height, radius, padding,
/// icon size and type scale. Without that, the chips drift apart every time a
/// label changes.
class FinanceChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Accent chips read as actions (Insights, Download); plain chips read as
  /// filters (the month selector).
  final bool accent;

  /// Optional trailing glyph, e.g. a chevron or an outward arrow.
  final IconData? trailingIcon;

  /// Replaces [icon] while keeping the same leading slot, used for a spinner.
  final Widget? leading;

  const FinanceChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
    this.trailingIcon,
    this.leading,
  });

  static const double height = 34;
  static const double radius = 9;
  static const double horizontalPadding = 10;
  static const double iconSize = 15;
  static const double iconGap = 7;
  static const double trailingGap = 4;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final foreground = accent ? p.accentText : p.textPrimary;
    final iconColor = accent ? p.accentText : p.textMuted;
    final enabled = onTap != null;

    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: accent ? p.accentText.withValues(alpha: 0.10) : p.surfaceAlt,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                leading ?? Icon(icon, size: iconSize, color: iconColor),
                const SizedBox(width: iconGap),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ofText(
                      size: 12,
                      weight: FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: trailingGap),
                  Icon(trailingIcon, size: iconSize, color: iconColor),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
