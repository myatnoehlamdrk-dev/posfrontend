import 'package:flutter/material.dart';

/// The shared wizard header: back button, "Step X of Y", progress rail, and a
/// completion check on the final step.
///
/// Extracted so the shop and registration wizards show exactly the same
/// progress treatment in exactly one place.
class WizardProgressHeader extends StatelessWidget {
  const WizardProgressHeader({
    super.key,
    required this.current,
    required this.total,
    required this.onBack,
    required this.backTooltip,
  });

  final int current;
  final int total;
  final VoidCallback onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : current / total;
    final complete = current >= total;
    final colorScheme = Theme.of(context).colorScheme;
    final primary = colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onBack,
                child: Semantics(
                  button: true,
                  label: backTooltip,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    color: colorScheme.onSurface,
                    size: 25,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Step $current of $total',
                  style: TextStyle(
                    color: primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: value.clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: primary.withValues(alpha: 0.15),
                      valueColor: AlwaysStoppedAnimation<Color>(primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            height: 44,
            child: complete
                ? Icon(
                    Icons.check_circle_rounded,
                    color: colorScheme.primary,
                    size: 22,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
