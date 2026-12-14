import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/operation_fee_style.dart';
import 'package:posfrontend/features/sale_analysis/presentation/overview/overview_data.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/bento_metric_cards.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/trend_delta.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

/// The phone version of the Finance Overview cards.
///
/// The compact layout shows the four headline figures in a 2×2 bento grid —
/// Net profit keeps the brand gradient — and puts the remaining six metrics in
/// a Side Analysis sheet reached from the cards or the strip below them. Wide
/// windows keep the full ten-card grid; this widget is only used on phones.
class MobileOverviewCards extends StatelessWidget {
  final OverviewMonth data;
  final OverviewMonth? previous;

  /// The selected year's months, oldest first. Used for the mini sparkbars.
  final List<OverviewMonth> series;

  const MobileOverviewCards({
    super.key,
    required this.data,
    required this.previous,
    required this.series,
  });

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    final revenueDelta = trendDelta(
      data.revenue,
      previous?.revenue,
      higherIsBetter: true,
    );
    final cogsDelta = trendDelta(
      data.cogs,
      previous?.cogs,
      higherIsBetter: false,
    );
    final grossDelta = trendDelta(
      data.grossProfit,
      previous?.grossProfit,
      higherIsBetter: true,
    );
    final netDelta = trendDelta(
      data.netProfit,
      previous?.netProfit,
      higherIsBetter: true,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BentoMetricGrid(
          gap: gap,
          cards: [
            BentoMetricCard(
              label: context.l10n.t('Revenue'),
              dotColor: AppColors.green,
              value: bentoAmount(data.revenue),
              delta: revenueDelta,
              supporting: previous == null
                  ? context.l10n.t('No earlier month on record')
                  : context.l10n
                        .t('vs. {v1} last month')
                        .replaceAll(
                          '{v1}',
                          bentoCompactMoney(previous!.revenue),
                        ),
              spark: _spark((m) => m.revenue),
              sparkColor: AppColors.green,
              onTap: () => _open(context, 'revenue'),
            ),
            BentoMetricCard(
              label: context.l10n.t('Cost of goods'),
              dotColor: AppColors.red,
              value: bentoAmount(data.cogs),
              delta: cogsDelta,
              supporting: data.revenue == 0
                  ? context.l10n.t('No sales this month')
                  : context.l10n
                        .t('{v1}% of revenue')
                        .replaceAll(
                          '{v1}',
                          (data.cogs / data.revenue * 100).toStringAsFixed(1),
                        ),
              spark: _spark((m) => m.cogs),
              sparkColor: AppColors.red,
              onTap: () => _open(context, 'cogs'),
            ),
            BentoMetricCard(
              label: context.l10n.t('Gross profit'),
              dotColor: context.palette.primary,
              value: bentoAmount(data.grossProfit),
              delta: grossDelta,
              supporting: context.l10n.t('Revenue minus cost of goods'),
              spark: _spark((m) => m.grossProfit),
              sparkColor: context.palette.primary,
              onTap: () => _open(context, 'gross'),
            ),
            BentoMetricCard(
              label: context.l10n.t('Net profit'),
              dotColor: Colors.white,
              value: bentoAmount(data.netProfit),
              delta: netDelta,
              supporting: context.l10n.t('After cost of goods and fees'),
              spark: _spark((m) => m.netProfit),
              hero: true,
              onTap: () => _open(context, 'net'),
            ),
          ],
        ),
        const SizedBox(height: gap),
        _SideAnalysisStrip(
          marginPct: data.marginPct,
          operationFee: data.operationFee,
          transactions: data.transactions,
          aov: data.aov,
          onTap: () => _open(context, 'all'),
        ),
      ],
    );
  }

  void _open(BuildContext context, String section) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.l10n.t('Side Analysis'),
      barrierColor: Colors.black.withValues(alpha: 0.4),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => Align(
        alignment: Alignment.centerRight,
        child: _SideAnalysisSheet(
          data: data,
          previous: previous,
          series: series,
          subtitle: _subtitle(context, section),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  String _subtitle(BuildContext context, String section) {
    final l = context.l10n;
    return switch (section) {
      'revenue' => l.t('Revenue drivers & basket breakdown'),
      'cogs' => l.t('Cost structure & gross margin ratio'),
      'gross' => l.t('Gross profit & margin health'),
      'net' => l.t('Net profit after operation fees'),
      _ => l.t('Margins, fees & basket efficiency'),
    };
  }

  /// Sparkbar values for the five months ending at [data]'s month, matching
  /// the compact five-bar look of the mock.
  List<double> _spark(double Function(OverviewMonth) pick) {
    final index = series.indexWhere(
      (m) =>
          m.month.year == data.month.year && m.month.month == data.month.month,
    );
    if (index < 0) return List<double>.filled(5, 0.12);
    final start = math.max(0, index - 4);
    final window = series.sublist(start, index + 1);
    final max = window.fold<double>(0, (m, x) => math.max(m, pick(x)));
    if (max <= 0) return List<double>.filled(window.length, 0.12);
    return [
      for (final m in window) (pick(m) / max).clamp(0.08, 1.0).toDouble(),
    ];
  }
}

// ------------------------------------------------------------- side analysis

class _SideAnalysisStrip extends StatelessWidget {
  final double marginPct;
  final double operationFee;
  final int transactions;
  final double aov;
  final VoidCallback onTap;

  const _SideAnalysisStrip({
    required this.marginPct,
    required this.operationFee,
    required this.transactions,
    required this.aov,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
            boxShadow: p.cardElevation,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.selectionTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '%',
                  style: ofText(
                    size: 12,
                    weight: FontWeight.w700,
                    color: p.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            context.l10n.t('Side Analysis'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ofText(
                              size: 12,
                              weight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: marginPct < 0 ? p.dangerBg : p.successBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${context.l10n.t('Margin')} '
                            '${marginPct.toStringAsFixed(1)}%',
                            style: ofText(
                              size: 10.5,
                              weight: FontWeight.w600,
                              color: marginPct < 0 ? p.dangerFg : p.successFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n
                          .t('Fee {v1} · {v2} Orders · AOV {v3}')
                          .replaceAll('{v1}', bentoCompactMoney(operationFee))
                          .replaceAll('{v2}', ofCount(transactions))
                          .replaceAll('{v3}', bentoCompactMoney(aov)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ofText(size: 11, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: p.chipBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideAnalysisSheet extends StatefulWidget {
  final OverviewMonth data;
  final OverviewMonth? previous;

  /// The selected year's months, oldest first — only used for sparkbars.
  final List<OverviewMonth> series;
  final String subtitle;

  const _SideAnalysisSheet({
    required this.data,
    required this.previous,
    required this.series,
    required this.subtitle,
  });

  @override
  State<_SideAnalysisSheet> createState() => _SideAnalysisSheetState();
}

class _SideAnalysisSheetState extends State<_SideAnalysisSheet> {
  /// 0 = all, 1 = margins & fees, 2 = orders & basket.
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final width = math.min(MediaQuery.sizeOf(context).width * 0.88, 345.0);
    return Material(
      color: p.scaffoldBg,
      child: SizedBox(
        width: width,
        height: double.infinity,
        child: SafeArea(
          left: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context),
              _filters(context),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_filter != 2) ...[
                        _sectionHeader(
                          context,
                          context.l10n.t('Margins & Deductions'),
                          context.l10n.t('2 metrics'),
                        ),
                        const SizedBox(height: 10),
                        _marginCard(context),
                        const SizedBox(height: 10),
                        _feeCard(context),
                      ],
                      if (_filter == 0) const SizedBox(height: 16),
                      if (_filter != 1) ...[
                        _sectionHeader(
                          context,
                          context.l10n.t('Order & Basket Volume'),
                          context.l10n.t('4 metrics'),
                        ),
                        const SizedBox(height: 10),
                        _ratioCard(
                          context,
                          label: context.l10n.t('Units sold'),
                          value: ofCount(widget.data.unitsSold),
                          delta: trendDelta(
                            widget.data.unitsSold,
                            widget.previous?.unitsSold,
                            higherIsBetter: true,
                          ),
                          supporting: context.l10n
                              .t('{v1} per transaction')
                              .replaceAll(
                                '{v1}',
                                widget.data.avgUnits.toStringAsFixed(1),
                              ),
                          spark: _sheetSpark((m) => m.unitsSold.toDouble()),
                          sparkColor: AppColors.blue,
                        ),
                        const SizedBox(height: 10),
                        _ratioCard(
                          context,
                          label: context.l10n.t('Transactions'),
                          value: ofCount(widget.data.transactions),
                          delta: trendDelta(
                            widget.data.transactions,
                            widget.previous?.transactions,
                            higherIsBetter: true,
                          ),
                          supporting: context.l10n.t(
                            'Paid and completed sales',
                          ),
                          spark: _sheetSpark((m) => m.transactions.toDouble()),
                          sparkColor: AppColors.blueBright,
                        ),
                        const SizedBox(height: 10),
                        _ratioCard(
                          context,
                          label: context.l10n.t('Average order value'),
                          value: ofMoney(widget.data.aov, digits: 0),
                          delta: trendDelta(
                            widget.data.aov,
                            widget.previous?.aov,
                            higherIsBetter: true,
                          ),
                          supporting: context.l10n.t('Revenue per transaction'),
                          spark: _sheetSpark((m) => m.aov),
                          sparkColor: AppColors.teal,
                        ),
                        const SizedBox(height: 10),
                        _ratioCard(
                          context,
                          label: context.l10n.t('Avg units / transaction'),
                          value: widget.data.avgUnits.toStringAsFixed(2),
                          delta: trendDelta(
                            widget.data.avgUnits,
                            widget.previous?.avgUnits,
                            higherIsBetter: true,
                          ),
                          supporting: context.l10n.t('Basket size per sale'),
                          spark: _sheetSpark((m) => m.avgUnits),
                          sparkColor: p.primary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      context.l10n.t('Back to Core Overview'),
                      style: ofText(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: p.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        context.l10n.t('Side Analysis'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ofText(
                          size: 16,
                          weight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  widget.subtitle,
                  style: ofText(size: 11, color: p.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: p.chipBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: p.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters(BuildContext context) {
    final p = context.palette;
    final filters = [
      '${context.l10n.t('All')} (6)',
      context.l10n.t('Margins & Fees'),
      context.l10n.t('Orders & Basket'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < filters.length; i++)
            GestureDetector(
              onTap: () => setState(() => _filter = i),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _filter == i ? p.primary : p.chipBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  filters[i],
                  style: ofText(
                    size: 11,
                    weight: FontWeight.w600,
                    color: _filter == i ? Colors.white : p.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title, String count) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: ofText(
              size: 10.5,
              weight: FontWeight.w700,
              color: p.textMuted,
              letterSpacing: 0.7,
            ),
          ),
        ),
        Text(count, style: ofText(size: 10.5, color: p.textMuted)),
      ],
    );
  }

  Widget _marginCard(BuildContext context) {
    final p = context.palette;
    final delta = trendDeltaPoints(
      widget.data.marginPct,
      widget.previous?.marginPct,
    );
    return _SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.t('Gross margin'),
                  style: ofText(
                    size: 12,
                    weight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
              BentoDeltaBadge(delta: delta, hero: false),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${widget.data.marginPct.toStringAsFixed(1)}%',
                style: ofText(
                  size: 22,
                  weight: FontWeight.w800,
                  color: p.textPrimary,
                  height: 1.05,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.t('Share of revenue kept as profit'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ofText(size: 11, color: p.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _progress(
            context,
            value: (widget.data.marginPct / 100).clamp(0.0, 1.0),
            color: p.primary,
          ),
        ],
      ),
    );
  }

  Widget _feeCard(BuildContext context) {
    final p = context.palette;
    final data = widget.data;
    final share = data.revenue == 0
        ? 0.0
        : data.operationFee / data.revenue * 100;
    final delta = trendDelta(
      data.operationFee,
      widget.previous?.operationFee,
      higherIsBetter: false,
    );
    return _SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.t('Operation fee'),
                  style: ofText(
                    size: 12,
                    weight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
              BentoDeltaBadge(delta: delta, hero: false),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  ofMoney(data.operationFee, digits: 0),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ofText(
                    size: 20,
                    weight: FontWeight.w800,
                    color: p.textPrimary,
                    height: 1.05,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n
                    .t('{v1}% of revenue')
                    .replaceAll('{v1}', share.toStringAsFixed(1)),
                style: ofText(
                  size: 11,
                  weight: FontWeight.w600,
                  color: AppColors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _progress(
            context,
            value: (share / 100).clamp(0.0, 1.0),
            color: AppColors.orange,
          ),
        ],
      ),
    );
  }

  Widget _ratioCard(
    BuildContext context, {
    required String label,
    required String value,
    required TrendDelta delta,
    required String supporting,
    required List<double> spark,
    required Color sparkColor,
  }) {
    final p = context.palette;
    return _SheetCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ofText(
                          size: 12,
                          weight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    BentoDeltaBadge(delta: delta, hero: false),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ofText(
                    size: 19,
                    weight: FontWeight.w800,
                    color: p.textPrimary,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  supporting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ofText(size: 11, color: p.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          BentoSparkBars(values: spark, color: sparkColor),
        ],
      ),
    );
  }

  Widget _progress(
    BuildContext context, {
    required double value,
    required Color color,
  }) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.toDouble(),
        minHeight: 8,
        backgroundColor: p.chipBg,
        color: color,
      ),
    );
  }

  List<double> _sheetSpark(double Function(OverviewMonth) pick) {
    final index = widget.series.indexWhere(
      (m) =>
          m.month.year == widget.data.month.year &&
          m.month.month == widget.data.month.month,
    );
    if (index < 0) return List<double>.filled(5, 0.12);
    final start = math.max(0, index - 4);
    final window = widget.series.sublist(start, index + 1);
    final max = window.fold<double>(0, (m, x) => math.max(m, pick(x)));
    if (max <= 0) return List<double>.filled(window.length, 0.12);
    return [
      for (final m in window) (pick(m) / max).clamp(0.08, 1.0).toDouble(),
    ];
  }
}

class _SheetCard extends StatelessWidget {
  final Widget child;

  const _SheetCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
        boxShadow: p.cardElevation,
      ),
      child: child,
    );
  }
}
