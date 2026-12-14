import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

/// Square, icon-only control for the Business Intelligence table toolbars.
///
/// The filter and column actions used to be labelled buttons, which crowded
/// the row and pushed the table down. This keeps them at one compact 38 px
/// square, with a tooltip for the name and a dot when a filter is active.
class BiToolbarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  /// Filter buttons show a tinted border and a dot while a range is applied.
  final bool active;

  /// Column actions use the accent colour; filters stay muted until active.
  final bool accentIcon;

  const BiToolbarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.accentIcon = false,
  });

  static const double size = 38;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final foreground = active
        ? p.primary
        : accentIcon
        ? p.accentText
        : p.textMuted;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active ? p.primary.withValues(alpha: 0.08) : p.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: active ? p.primary : p.border),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 18, color: foreground),
              if (active)
                Positioned(
                  right: 1,
                  top: 1,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: p.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
