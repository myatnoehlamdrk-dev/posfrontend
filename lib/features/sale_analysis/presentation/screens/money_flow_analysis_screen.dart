import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:posfrontend/features/sale_analysis/presentation/money_flow/cash_flow_trend_chart.dart';
import 'package:posfrontend/features/sale_analysis/presentation/money_flow/money_flow_data.dart';
import 'package:posfrontend/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:posfrontend/features/sale_analysis/presentation/viewmodels/finance_view_model.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/operation_fee_style.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/widgets/summary_card.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/bento_metric_cards.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/month_filter_button.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/month_picker.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/trend_delta.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_drawer.dart';
import 'package:posfrontend/shared/widgets/app_empty_state.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';
import 'package:posfrontend/shared/widgets/app_shell.dart';
import 'package:posfrontend/shared/widgets/exact_value_reveal.dart';
import 'package:posfrontend/shared/widgets/refreshable_body.dart';
import 'package:posfrontend/shared/widgets/skeleton.dart';

/// Money Flow dashboard for the Finance section.
///
/// One month at a time (chosen from a calendar), four figures — inflow,
/// total outflow (purchases, product opening stock and stock additions), the
/// operation-fee cost from the shop's rules, and net cash flow after both —
/// plus the monthly trend for the selected year.
class MoneyFlowAnalysisScreen extends StatefulWidget {
  final bool embedded;

  /// Changes whenever the parent knows fee rules may have changed; the screen
  /// then refetches its monthly figures.
  final int refreshToken;

  const MoneyFlowAnalysisScreen({
    super.key,
    this.embedded = false,
    this.refreshToken = 0,
  });

  @override
  State<MoneyFlowAnalysisScreen> createState() =>
      _MoneyFlowAnalysisScreenState();
}

class _MoneyFlowAnalysisScreenState extends State<MoneyFlowAnalysisScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late final FinanceViewModel _vm;

  /// The month on screen. Opens on the current month rather than a date that
  /// was frozen into the source when the screen was written.
  DateTime _month = _nowMonth();

  static DateTime _nowMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  /// The card carrying the theme highlight. Tapping another card moves it.
  /// Starts on Net cash flow, the headline figure.
  int _highlightedCard = 3;

  /// Year shown in the cash-flow trend chart (independent of the month filter).
  int _chartYear = DateTime.now().year;

  /// Earliest month the picker can reach: January of the first year the
  /// account has data for, falling back to the selected year while the
  /// finance data is still loading.
  DateTime get _firstMonth {
    var year = _month.year;
    for (final y in _vm.years) {
      if (y < year) year = y;
    }
    return DateTime(year, 1);
  }

  /// Latest month the picker can reach: there is no data for future months.
  DateTime get _lastMonth => _nowMonth();

  @override
  void initState() {
    super.initState();
    _vm = FinanceViewModel(repository: DashboardRepositoryImpl());
    _vm.load(year: _month.year);
  }

  @override
  void didUpdateWidget(covariant MoneyFlowAnalysisScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _vm.load(year: _month.year);
    }
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final content = _buildContent(context);
        if (widget.embedded) return content;

        return AppShell(
          active: DrawerDestination.saleAnalysis,
          scaffoldKey: _scaffoldKey,
          backgroundColor: Colors.transparent,
          wrap: (_, shell) => shell,
          body: (context, isWide) => SafeArea(
            child: Column(
              children: [
                AppScreenTopBar(
                  title: context.l10n.t('Money Flow Analysis'),
                  showMenuButton: !isWide,
                  onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
                ),
                Expanded(child: content),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context) {
    final p = context.palette;
    // Real figures only: the month exists on screen if the API returned it.
    final month = _vm.monthFor(_month);
    final previous = _vm.previousMonthOf(_month);
    // Trend chart uses real data only (no demo fallback).
    final chartMonths = _vm.yearMonths(_chartYear);
    final selectedIndex = _month.month - 1;

    return Container(
      color: p.scaffoldBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isDesktop = width >= 1100;
          final isTablet = width >= 700;
          final pagePadding = isDesktop
              ? 32.0
              : isTablet
              ? 24.0
              : 16.0;
          final columns = isDesktop
              ? 4
              : isTablet
              ? 2
              : 1;

          return RefreshableBody(
            onRefresh: () => _vm.load(year: _month.year),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                pagePadding,
                pagePadding,
                pagePadding,
                pagePadding + 8,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1450),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _heading(),
                      const SizedBox(height: 20),
                      if (month == null)
                        _vm.isLoading
                            ? _MoneyFlowSkeleton(columns: columns)
                            : _emptyMonth(p)
                      else ...[
                        _cards(
                          month: month,
                          previous: previous,
                          yearMonths: chartMonths,
                          selectedIndex: selectedIndex,
                          columns: columns,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.l10n.t('All amounts in MMK.'),
                          style: ofText(size: 11, color: p.textMuted),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Text(
                              context.l10n.t('Cash flow trend'),
                              style: ofText(
                                size: 16,
                                weight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            DropdownButton<int>(
                              value: _chartYear,
                              items: _vm.years.isNotEmpty
                                  ? _vm.years
                                        .map(
                                          (y) => DropdownMenuItem(
                                            value: y,
                                            child: Text('$y'),
                                          ),
                                        )
                                        .toList()
                                  : [
                                      DropdownMenuItem(
                                        value: _chartYear,
                                        child: Text('$_chartYear'),
                                      ),
                                    ],
                              onChanged: (y) {
                                if (y != null && y != _chartYear) {
                                  setState(() => _chartYear = y);
                                  _vm.load(year: y);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _trend(
                          p: p,
                          yearMonths: chartMonths,
                          selectedIndex: selectedIndex,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The tab already names the screen, so only the month picker remains.
  Widget _heading() {
    final monthButton = MonthFilterButton(month: _month, onPressed: _pickMonth);
    return Align(alignment: Alignment.centerRight, child: monthButton);
  }

  Widget _cards({
    required MoneyFlowMonth month,
    required MoneyFlowMonth? previous,
    required List<MoneyFlowMonth> yearMonths,
    required int selectedIndex,
    required int columns,
  }) {
    final p = context.palette;
    final inflowDelta = trendDelta(
      month.inflow,
      previous?.inflow,
      higherIsBetter: true,
    );
    final outflowDelta = trendDelta(
      month.outflow,
      previous?.outflow,
      higherIsBetter: false,
    );
    final feeDelta = trendDelta(
      month.operationFee,
      previous?.operationFee,
      higherIsBetter: false,
    );
    final netDelta = trendDelta(month.net, previous?.net, higherIsBetter: true);
    final feeShare = month.inflow == 0
        ? 0.0
        : month.operationFee / month.inflow * 100;

    if (columns == 1) {
      return BentoMetricGrid(
        cards: [
          BentoMetricCard(
            label: context.l10n.t('Total inflow'),
            dotColor: AppColors.green,
            value: bentoAmount(month.inflow),
            delta: inflowDelta,
            supporting: previous == null
                ? context.l10n.t('No earlier month on record')
                : context.l10n
                      .t('vs. {v1} last month')
                      .replaceAll('{v1}', bentoCompactMoney(previous.inflow)),
            spark: _sparkValues(yearMonths, selectedIndex, (m) => m.inflow),
            sparkColor: AppColors.green,
          ),
          BentoMetricCard(
            label: context.l10n.t('Total outflow'),
            dotColor: AppColors.red,
            value: bentoAmount(month.outflow),
            delta: outflowDelta,
            supporting: previous == null
                ? context.l10n.t('No earlier month on record')
                : context.l10n
                      .t('vs. {v1} last month')
                      .replaceAll('{v1}', bentoCompactMoney(previous.outflow)),
            spark: _sparkValues(yearMonths, selectedIndex, (m) => m.outflow),
            sparkColor: AppColors.red,
          ),
          BentoMetricCard(
            label: context.l10n.t('Operation fee'),
            dotColor: AppColors.orange,
            value: bentoAmount(month.operationFee),
            delta: feeDelta,
            supporting: context.l10n
                .t('{v1}% of inflow')
                .replaceAll('{v1}', feeShare.toStringAsFixed(1)),
            spark: _sparkValues(
              yearMonths,
              selectedIndex,
              (m) => m.operationFee,
            ),
            sparkColor: AppColors.orange,
          ),
          BentoMetricCard(
            label: context.l10n.t('Net cash flow'),
            dotColor: Colors.white,
            value: bentoAmount(month.net),
            delta: netDelta,
            supporting: context.l10n.t('Inflow minus outflow and fees'),
            spark: _sparkValues(yearMonths, selectedIndex, (m) => m.net),
            hero: true,
          ),
        ],
      );
    }

    const gap = 16.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            OfSummaryCard(
              width: width,
              highlight: _highlightedCard == 0,
              onTap: () => setState(() => _highlightedCard = 0),
              label: context.l10n.t('Total inflow'),
              value: month.inflow,
              format: (v) => ofMoney(v, digits: 0),
              exact: ofMoney(month.inflow),
              badgeText: inflowDelta.text,
              badgeUp: inflowDelta.up,
              badgeTone: inflowDelta.tone,
              supporting: previous == null
                  ? context.l10n.t('No earlier month on record')
                  : context.l10n
                        .t('vs. {v1} last month')
                        .replaceAll(
                          '{v1}',
                          ofMoney(previous.inflow, digits: 0),
                        ),
              footer: Align(
                alignment: Alignment.centerRight,
                child: OfSparkBars(
                  color: _highlightedCard == 0
                      ? Colors.white.withValues(alpha: 0.85)
                      : AppColors.green,
                  values: _sparkValues(
                    yearMonths,
                    selectedIndex,
                    (m) => m.inflow,
                  ),
                ),
              ),
            ),
            OfSummaryCard(
              width: width,
              highlight: _highlightedCard == 1,
              onTap: () => setState(() => _highlightedCard = 1),
              label: context.l10n.t('Total outflow'),
              value: month.outflow,
              format: (v) => ofMoney(v, digits: 0),
              exact: ofMoney(month.outflow),
              badgeText: outflowDelta.text,
              badgeUp: outflowDelta.up,
              badgeTone: outflowDelta.tone,
              supporting: previous == null
                  ? context.l10n.t('No earlier month on record')
                  : context.l10n
                        .t('vs. {v1} last month')
                        .replaceAll(
                          '{v1}',
                          ofMoney(previous.outflow, digits: 0),
                        ),
              footer: Align(
                alignment: Alignment.centerRight,
                child: OfSparkBars(
                  color: _highlightedCard == 1
                      ? Colors.white.withValues(alpha: 0.85)
                      : AppColors.red,
                  values: _sparkValues(
                    yearMonths,
                    selectedIndex,
                    (m) => m.outflow,
                  ),
                ),
              ),
            ),
            OfSummaryCard(
              width: width,
              highlight: _highlightedCard == 2,
              onTap: () => setState(() => _highlightedCard = 2),
              label: context.l10n.t('Operation fee'),
              value: month.operationFee,
              format: (v) => ofMoney(v, digits: 0),
              exact: ofMoney(month.operationFee),
              badgeText: feeDelta.text,
              badgeUp: feeDelta.up,
              badgeTone: feeDelta.tone,
              supporting: context.l10n
                  .t('{v1}% of inflow')
                  .replaceAll('{v1}', feeShare.toStringAsFixed(1)),
              footer: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (feeShare / 100).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: _highlightedCard == 2
                      ? Colors.white.withValues(alpha: 0.28)
                      : p.chipBg,
                  color: _highlightedCard == 2 ? Colors.white : p.primary,
                ),
              ),
            ),
            OfSummaryCard(
              width: width,
              highlight: _highlightedCard == 3,
              onTap: () => setState(() => _highlightedCard = 3),
              label: context.l10n.t('Net cash flow'),
              value: month.net,
              format: (v) => ofMoney(v, digits: 0),
              exact: ofMoney(month.net),
              badgeText: netDelta.text,
              badgeUp: netDelta.up,
              badgeTone: netDelta.tone,
              supporting: context.l10n.t('Inflow minus outflow and fees'),
              footer: Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _MiniStat(
                    label: context.l10n.t('Inflow'),
                    value: moneyFlowCompact(month.inflow),
                    exact: ofMoney(month.inflow),
                    onHighlight: _highlightedCard == 3,
                  ),
                  _MiniStat(
                    label: context.l10n.t('Outflow'),
                    value: moneyFlowCompact(month.outflow),
                    exact: ofMoney(month.outflow),
                    onHighlight: _highlightedCard == 3,
                  ),
                  _MiniStat(
                    label: context.l10n.t('Fees'),
                    value: moneyFlowCompact(month.operationFee),
                    exact: ofMoney(month.operationFee),
                    onHighlight: _highlightedCard == 3,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _trend({
    required AppPalette p,
    required List<MoneyFlowMonth> yearMonths,
    required int selectedIndex,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n
              .t('Inflow vs outflow by month · {v1}')
              .replaceAll('{v1}', '$_chartYear'),
          style: ofText(size: 11.5, color: p.textMuted),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _legendDot(p, AppColors.green, context.l10n.t('Inflow')),
            const SizedBox(width: 16),
            _legendDot(p, AppColors.red, context.l10n.t('Outflow')),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 260,
          child: CashFlowTrendChart(
            months: yearMonths,
            highlightIndex: selectedIndex,
          ),
        ),
      ],
    );
  }

  Widget _emptyMonth(AppPalette p) {
    return AppEmptyState(
      title: context.l10n
          .t('No money flow data for {v1}')
          .replaceAll('{v1}', moneyFlowMonthLabel(_month)),
      subtitle: context.l10n.t('Try a different month.'),
      icon: Icons.account_balance_wallet_outlined,
    );
  }

  Widget _legendDot(AppPalette p, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: ofText(size: 11, color: p.textSecondary)),
      ],
    );
  }

  List<double> _sparkValues(
    List<MoneyFlowMonth> yearMonths,
    int selectedIndex,
    double Function(MoneyFlowMonth) pick,
  ) {
    final start = math.max(0, selectedIndex - 6);
    final window = yearMonths.sublist(start, selectedIndex + 1);
    final max = window.fold<double>(0, (m, x) => math.max(m, pick(x)));
    if (max <= 0) return List<double>.filled(window.length, 0.12);
    return [
      for (final m in window) (pick(m) / max).clamp(0.08, 1.0).toDouble(),
    ];
  }

  Future<void> _pickMonth() async {
    final picked = await showMonthPicker(
      context: context,
      initialMonth: _month,
      firstMonth: _firstMonth,
      lastMonth: _lastMonth,
    );
    if (picked != null && mounted) {
      final newMonth = DateTime(picked.year, picked.month);
      setState(() => _month = newMonth);
      if (newMonth.year != _vm.selectedYear) {
        _vm.load(year: newMonth.year);
      }
    }
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  /// Full figure behind the compact [value] (`340K` → `340,000`).
  final String? exact;
  final bool onHighlight;

  const _MiniStat({
    required this.label,
    required this.value,
    this.exact,
    this.onHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: ofText(
            size: 10.5,
            color: onHighlight
                ? Colors.white.withValues(alpha: 0.7)
                : p.textMuted,
          ),
        ),
        const SizedBox(width: 4),
        if (exact == null)
          Text(
            value,
            style: ofText(
              size: 11,
              weight: FontWeight.w600,
              color: onHighlight ? Colors.white : p.textPrimary,
            ),
          )
        else
          ExactValueReveal(
            exact: exact!,
            label: label,
            child: Text(
              value,
              style: ofText(
                size: 11,
                weight: FontWeight.w600,
                color: onHighlight ? Colors.white : p.textPrimary,
              ),
            ),
          ),
      ],
    );
  }
}

/// Placeholder for the Money Flow cards while the first response is in flight.
///
/// Four cards, the same four the real grid draws, so the layout does not jump
/// when the figures land.
class _MoneyFlowSkeleton extends StatelessWidget {
  final int columns;
  const _MoneyFlowSkeleton({required this.columns});

  @override
  Widget build(BuildContext context) {
    if (columns == 1) {
      Widget card() => const SkeletonCard(
        radius: 20,
        padding: EdgeInsets.all(14),
        child: SizedBox(
          height: 94,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonBox(width: 74, height: 11, radius: 4),
              SkeletonBox(width: 86, height: 20, radius: 6),
              SkeletonBox(width: 62, height: 10, radius: 4),
            ],
          ),
        ),
      );
      return BentoMetricGrid(cards: [for (var i = 0; i < 4; i++) card()]);
    }

    const gap = 16.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < 4; i++)
              SizedBox(
                width: width,
                child: const SkeletonCard(
                  radius: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 84, height: 12, radius: 4),
                      SizedBox(height: 12),
                      SkeletonBox(width: 150, height: 26, radius: 6),
                      SizedBox(height: 10),
                      SkeletonBox(width: 130, height: 11, radius: 4),
                      SizedBox(height: 24),
                      SkeletonBox(width: 72, height: 18, radius: 4),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
