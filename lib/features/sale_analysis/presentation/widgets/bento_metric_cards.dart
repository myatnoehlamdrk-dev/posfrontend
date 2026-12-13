import 'package:flutter/material.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/operation_fee_style.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/widgets/summary_card.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/trend_delta.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

/// The compact KPI card used by the phone layouts of the Finance screens.
///
/// One card carries a status dot, label, trend pill, a unit micro-label
/// (`MMK` / `%`), the figure and a supporting line with optional sparkbars.
/// [hero] paints the headline figure on the brand gradient.
class BentoMetricCard extends StatelessWidget {
  final String label;
  final Color? dotColor;
  final String value;

  /// Small unit caption above [value]. Use `%` for ratios.
  final String microLabel;

  /// Month-over-month movement. Omit when there is nothing to compare.
  final TrendDelta? delta;
  final String supporting;
  final List<double> spark;
  final Color? sparkColor;
  final bool hero;
  final VoidCallback? onTap;

  const BentoMetricCard({
    super.key,
    required this.label,
    this.dotColor,
    required this.value,
    this.microLabel = 'MMK',
    this.delta,
    required this.supporting,
    this.spark = const [],
    this.sparkColor,
    this.hero = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final labelColor = hero
        ? Colors.white.withValues(alpha: 0.9)
        : p.textSecondary;
    final microColor = hero ? Colors.white.withValues(alpha: 0.7) : p.textMuted;
    final valueColor = hero ? Colors.white : p.textPrimary;
    final supportingColor = hero
        ? Colors.white.withValues(alpha: 0.75)
        : p.textMuted;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            gradient: hero
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF6C47FF), Color(0xFF4E2DD6)],
                  )
                : null,
            color: hero ? null : p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: hero ? Colors.transparent : p.border),
            boxShadow: p.cardElevation,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                if (hero)
                  Positioned(
                    right: -20,
                    top: -20,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 94),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            if (dotColor != null) ...[
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: hero
                                      ? const Color(0xFF6EE7B7)
                                      : dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ofText(
                                  size: 11.5,
                                  weight: FontWeight.w600,
                                  color: labelColor,
                                ),
                              ),
                            ),
                            if (delta != null) ...[
                              const SizedBox(width: 4),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 64),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: BentoDeltaBadge(
                                    delta: delta!,
                                    hero: hero,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              microLabel,
                              style: ofText(
                                size: 10,
                                weight: FontWeight.w600,
                                color: microColor,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 1),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                value,
                                maxLines: 1,
                                style: ofText(
                                  size: 19,
                                  weight: FontWeight.w800,
                                  color: valueColor,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                supporting,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ofText(
                                  size: 10.5,
                                  color: supportingColor,
                                ),
                              ),
                            ),
                            if (spark.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              BentoSparkBars(
                                values: spark,
                                color: hero
                                    ? Colors.white
                                    : (sparkColor ?? p.primary),
                              ),
                            ],
                          ],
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

/// Lays [cards] out two per row, the rows sharing a height so the 2×2 bento
/// stays even when one label is longer than the other.
class BentoMetricGrid extends StatelessWidget {
  final List<Widget> cards;
  final double gap;

  const BentoMetricGrid({super.key, required this.cards, this.gap = 10});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: gap));
      final hasRight = i + 1 < cards.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[i]),
              if (hasRight) ...[
                SizedBox(width: gap),
                Expanded(child: cards[i + 1]),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

/// The rounded trend pill on a [BentoMetricCard].
class BentoDeltaBadge extends StatelessWidget {
  final TrendDelta delta;
  final bool hero;

  const BentoDeltaBadge({super.key, required this.delta, required this.hero});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Color background;
    final Color foreground;
    if (hero) {
      background = Colors.white.withValues(alpha: 0.18);
      foreground = Colors.white;
    } else if (delta.tone == OfBadgeTone.danger) {
      background = p.dangerBg;
      foreground = p.dangerFg;
    } else if (delta.tone == OfBadgeTone.success) {
      background = p.successBg;
      foreground = p.successFg;
    } else {
      background = p.chipBg;
      foreground = p.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (delta.tone != OfBadgeTone.neutral) ...[
            Icon(
              delta.up ? Icons.arrow_upward : Icons.arrow_downward,
              size: 9,
              color: foreground,
            ),
            const SizedBox(width: 1),
          ],
          Text(
            delta.text,
            style: ofText(size: 10, weight: FontWeight.w700, color: foreground),
          ),
        ],
      ),
    );
  }
}

/// Five mini bars, scaled 0..1, drawn at the bottom of a [BentoMetricCard].
///
/// Longer series keep their latest five values so the card does not widen as
/// more months come back from the API.
class BentoSparkBars extends StatelessWidget {
  final List<double> values;
  final Color color;

  const BentoSparkBars({super.key, required this.values, required this.color});

  @override
  Widget build(BuildContext context) {
    final bars = values.length > 5 ? values.sublist(values.length - 5) : values;
    return SizedBox(
      height: 14,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in bars)
            Container(
              width: 3,
              height: 3 + v * 11,
              margin: const EdgeInsets.only(left: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.35 + v * 0.6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}

/// A whole amount with grouped thousands and no unit: `110,000`.
String bentoAmount(num value, {int digits = 0}) =>
    ofMoney(value, digits: digits).replaceFirst('MMK ', '');

/// A short money figure for supporting lines: `MMK 4.5M` / `MMK 35.8K`.
String bentoCompactMoney(num value) {
  final abs = value.abs();
  if (abs >= 1000000) return 'MMK ${(value / 1000000).toStringAsFixed(1)}M';
  if (abs >= 1000) return 'MMK ${(value / 1000).toStringAsFixed(1)}K';
  return ofMoney(value, digits: 0);
}
