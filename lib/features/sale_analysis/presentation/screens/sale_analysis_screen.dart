import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:posfrontend/features/dashboard/presentation/screens/sales_reports_screen.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/operation_fee_controller_page.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/operation_fee_style.dart';
import 'package:posfrontend/features/sale_analysis/presentation/operation_fee/widgets/summary_card.dart';
import 'package:posfrontend/features/sale_analysis/presentation/overview/overview_data.dart';
import 'package:posfrontend/features/sale_analysis/presentation/overview/profit_trend_chart.dart';
import 'package:posfrontend/features/sale_analysis/presentation/screens/money_flow_analysis_screen.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/finance_chip.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/month_filter_button.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/month_picker.dart';
import 'package:posfrontend/features/sale_analysis/presentation/widgets/trend_delta.dart';
import 'package:posfrontend/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:posfrontend/features/sale_analysis/presentation/viewmodels/finance_view_model.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_drawer.dart';
import 'package:posfrontend/shared/widgets/app_empty_state.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';
import 'package:posfrontend/shared/widgets/app_shell.dart';
import 'package:posfrontend/shared/widgets/skeleton.dart';

class SaleAnalysisScreen extends StatefulWidget {
  const SaleAnalysisScreen({super.key});

  @override
  State<SaleAnalysisScreen> createState() => _SaleAnalysisScreenState();
}

class _SaleAnalysisScreenState extends State<SaleAnalysisScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final TabController _tabController;
  late final FinanceViewModel _vm;

  /// The month on screen. Opens on the current month rather than a date that
  /// was frozen into the source when the screen was written.
  DateTime _overviewMonth = _nowMonth();

  static DateTime _nowMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  /// Earliest month the picker can reach: January of the first year the
  /// account has data for, falling back to the selected year while the
  /// finance data is still loading.
  DateTime get _firstMonth {
    var year = _overviewMonth.year;
    for (final y in _vm.years) {
      if (y < year) year = y;
    }
    return DateTime(year, 1);
  }

  /// Latest month the picker can reach: there is no data for future months.
  DateTime get _lastMonth => _nowMonth();

  /// Bumped whenever fee rules may have changed (e.g. tab switch back from
  /// Operation Fee) so the embedded screens refetch their figures.
  int _dataRevision = 0;

  /// The Overview card carrying the theme highlight. Tapping another card
  /// moves it; it starts on Net profit, the headline figure.
  int _overviewHighlightedCard = 9;

  /// The four headline cards are always visible; the other six are secondary
  /// and stay behind the "More metrics" toggle until the user asks for them.
  bool _showAllMetrics = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    _vm = FinanceViewModel(repository: DashboardRepositoryImpl());
    _vm.load(year: _overviewMonth.year);
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    // Rules can be edited in the Operation Fee tab, so reload when the user
    // comes back to Overview or Money Flow.
    setState(() => _dataRevision++);
    _vm.load(year: _overviewMonth.year);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        return AppShell(
          active: DrawerDestination.saleAnalysis,
          scaffoldKey: _scaffoldKey,
          backgroundColor: Colors.transparent,
          wrap: (_, shell) => shell,
          body: (context, isWide) => SafeArea(
            child: Column(
              children: [
                AppScreenTopBar(
                  title: context.l10n.t('Finance'),
                  showMenuButton: !isWide,
                  onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
                ),
                TabBar(
                  controller: _tabController,
                  tabs: [
                    Tab(text: context.l10n.t('Overview')),
                    Tab(text: context.l10n.t('Money Flow')),
                    Tab(text: context.l10n.t('Operation Fee')),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildOverview(),
                      MoneyFlowAnalysisScreen(
                        embedded: true,
                        refreshToken: _dataRevision,
                      ),
                      const OperationFeeControllerPage(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------- overview

  Widget _buildOverview() {
    final p = context.palette;
    // Real figures only: the month exists on screen if the API returned it.
    final realMonth = _vm.monthFor(_overviewMonth);
    final data = realMonth == null
        ? null
        : OverviewMonth(
            month: _overviewMonth,
            revenue: realMonth.inflow,
            cogsValue: _vm.cogsFor(_overviewMonth.month).toDouble(),
            operationFee: realMonth.operationFee,
            unitsSold: _vm.unitsFor(_overviewMonth.month),
            transactions: _vm.txnsFor(_overviewMonth.month),
          );
    final previousReal = _vm.previousMonthOf(_overviewMonth);
    final previous = previousReal == null
        ? null
        : OverviewMonth(
            month: previousReal.month,
            revenue: previousReal.inflow,
            cogsValue: _vm.cogsFor(previousReal.month.month).toDouble(),
            operationFee: previousReal.operationFee,
            unitsSold: _vm.unitsFor(previousReal.month.month),
            transactions: _vm.txnsFor(previousReal.month.month),
          );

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

          return SingleChildScrollView(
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
                    _overviewControls(),
                    const SizedBox(height: 20),
                    if (data == null)
                      _vm.isLoading
                          ? _OverviewSkeleton(columns: columns)
                          : _emptyOverview(p)
                    else ...[
                      _overviewCards(
                        data: data,
                        previous: previous,
                        columns: columns,
                      ),
                      const SizedBox(height: 10),
                      _secondaryMetricsDisclosure(
                        data: data,
                        previous: previous,
                      ),
                      const SizedBox(height: 20),
                      // The trend belongs with the headline figures, so it
                      // follows the collapsed disclosure bar. Expanding the
                      // drawer pushes it down, which is the user's choice.
                      _profitTrendCard(data),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The overview's single top row: Insights on the left, the active month on
  /// the right. The old "Sales overview" title and its caption were removed
  /// because the tab already names the screen.
  Widget _overviewControls() {
    final intelligenceButton = FinanceChip(
      icon: Icons.insights_outlined,
      label: context.l10n.t('Insights'),
      accent: true,
      trailingIcon: Icons.arrow_outward_rounded,
      onTap: () => Navigator.of(context).push(SalesReportsScreen.route()),
    );

    final monthButton = MonthFilterButton(
      month: _overviewMonth,
      onPressed: _pickOverviewMonth,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: intelligenceButton),
        Flexible(child: monthButton),
      ],
    );
  }

  /// The disclosure bar under the headline cards: the unit note on the left and
  /// a compact pill that reveals the six secondary metrics. The drawer sits
  /// between the bar and the profit trend so the collapsed state shows the
  /// trend immediately below the four main cards.
  Widget _secondaryMetricsDisclosure({
    required OverviewMonth data,
    required OverviewMonth? previous,
  }) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.t('All amounts in MMK.'),
                style: ofText(size: 11, color: p.textMuted),
              ),
            ),
            const SizedBox(width: 12),
            _metricsTogglePill(p),
          ],
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(height: 0, width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _secondaryMetricsDrawer(data: data, previous: previous),
          ),
          crossFadeState: _showAllMetrics
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 320),
          sizeCurve: Curves.easeOutCubic,
          firstCurve: const Interval(0.25, 0.75, curve: Curves.easeOut),
          secondCurve: const Interval(0.4, 1, curve: Curves.easeIn),
          alignment: Alignment.topCenter,
        ),
      ],
    );
  }

  Widget _metricsTogglePill(AppPalette p) {
    final label = _showAllMetrics
        ? context.l10n.t('Hide Metrics')
        : '+ ${context.l10n.t('More Metrics ({v1})').replaceAll('{v1}', '6')}';

    return Semantics(
      button: true,
      expanded: _showAllMetrics,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _showAllMetrics = !_showAllMetrics),
          borderRadius: BorderRadius.circular(999),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.border),
              boxShadow: p.cardElevation,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: p.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: ofText(
                    size: 12,
                    weight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: _showAllMetrics ? 0.5 : 0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: p.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The compact, visually subordinate secondary breakdown from the reference
  /// layout: a header row with a Collapse action and six mini tiles that reflow
  /// 2 / 3 / 6 across phone, tablet and desktop.
  Widget _secondaryMetricsDrawer({
    required OverviewMonth data,
    required OverviewMonth? previous,
  }) {
    final p = context.palette;
    final feeShare = data.revenue == 0
        ? 0.0
        : data.operationFee / data.revenue * 100;

    final tiles = <_SecondaryMetric>[
      _SecondaryMetric(
        label: context.l10n.t('Gross margin'),
        value: '${data.marginPct.toStringAsFixed(1)}%',
        delta: trendDelta(
          data.marginPct,
          previous?.marginPct,
          higherIsBetter: true,
        ),
        note: context.l10n.t('Kept as profit'),
      ),
      _SecondaryMetric(
        label: context.l10n.t('Operation fee'),
        value: ofMoney(data.operationFee),
        delta: trendDelta(
          data.operationFee,
          previous?.operationFee,
          higherIsBetter: false,
        ),
        note: data.revenue == 0
            ? context.l10n.t('No sales this month')
            : context.l10n
                  .t('{v1}% of revenue')
                  .replaceAll('{v1}', feeShare.toStringAsFixed(1)),
      ),
      _SecondaryMetric(
        label: context.l10n.t('Units sold'),
        value: ofCount(data.unitsSold),
        delta: trendDelta(
          data.unitsSold,
          previous?.unitsSold,
          higherIsBetter: true,
        ),
        note: context.l10n
            .t('{v1} per txn')
            .replaceAll('{v1}', data.avgUnits.toStringAsFixed(1)),
      ),
      _SecondaryMetric(
        label: context.l10n.t('Transactions'),
        value: ofCount(data.transactions),
        delta: trendDelta(
          data.transactions,
          previous?.transactions,
          higherIsBetter: true,
        ),
        note: context.l10n.t('Completed sales'),
      ),
      _SecondaryMetric(
        label: context.l10n.t('Average order value'),
        value: ofMoney(data.aov),
        delta: trendDelta(data.aov, previous?.aov, higherIsBetter: true),
        note: context.l10n.t('Per transaction'),
      ),
      _SecondaryMetric(
        label: context.l10n.t('Avg units / transaction'),
        value: data.avgUnits.toStringAsFixed(2),
        delta: trendDelta(
          data.avgUnits,
          previous?.avgUnits,
          higherIsBetter: true,
        ),
        note: context.l10n.t('Basket size'),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
        boxShadow: p.cardElevation,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n
                      .t('Secondary Breakdown · Unit & Fee Efficiency')
                      .toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ofText(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: p.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() => _showAllMetrics = false),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    context.l10n.t('Collapse'),
                    style: ofText(
                      size: 11,
                      weight: FontWeight.w600,
                      color: p.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              final columns = constraints.maxWidth >= 1024
                  ? 6
                  : constraints.maxWidth >= 640
                  ? 3
                  : 2;
              final width = (constraints.maxWidth - gap * (columns - 1)) /
                  columns;

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final tile in tiles)
                    _SecondaryMetricTile(width: width, metric: tile),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _overviewCards({
    required OverviewMonth data,
    required OverviewMonth? previous,
    required int columns,
  }) {
    final p = context.palette;
    const gap = 16.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _metricWidth(constraints.maxWidth, columns, gap);

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            _metricCard(
              width: width,
              index: 0,
              label: context.l10n.t('Revenue'),
              value: data.revenue,
              format: _moneyCounter(data.revenue),
              exact: ofMoney(data.revenue),
              delta: trendDelta(
                data.revenue,
                previous?.revenue,
                higherIsBetter: true,
              ),
              supporting: previous == null
                  ? context.l10n.t('No earlier month on record')
                  : context.l10n
                        .t('vs. {v1} last month')
                        .replaceAll('{v1}', _money(previous.revenue)),
              supportingExact: previous == null
                  ? null
                  : context.l10n
                        .t('vs. {v1} last month')
                        .replaceAll('{v1}', ofMoney(previous.revenue)),
              spark: _spark((m) => m.revenue),
              sparkColor: AppColors.green,
            ),
            _metricCard(
              width: width,
              index: 1,
              label: context.l10n.t('Cost of goods'),
              value: data.cogs,
              format: _moneyCounter(data.cogs),
              exact: ofMoney(data.cogs),
              delta: trendDelta(
                data.cogs,
                previous?.cogs,
                higherIsBetter: false,
              ),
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
            ),
            _metricCard(
              width: width,
              index: 2,
              label: context.l10n.t('Gross profit'),
              value: data.grossProfit,
              format: _moneyCounter(data.grossProfit),
              exact: ofMoney(data.grossProfit),
              delta: trendDelta(
                data.grossProfit,
                previous?.grossProfit,
                higherIsBetter: true,
              ),
              supporting: context.l10n.t('Revenue minus cost of goods'),
              spark: _spark((m) => m.grossProfit),
              sparkColor: p.primary,
            ),
            _metricCard(
              width: width,
              index: 9,
              label: context.l10n.t('Net profit'),
              value: data.netProfit,
              format: _moneyCounter(data.netProfit),
              exact: ofMoney(data.netProfit),
              delta: trendDelta(
                data.netProfit,
                previous?.netProfit,
                higherIsBetter: true,
              ),
              supporting: context.l10n.t('After cost of goods and fees'),
              spark: _spark((m) => m.netProfit),
              sparkColor: p.accentText,
            ),
          ],
        );
      },
    );
  }

  /// One KPI card in the Overview grid. The tap moves the theme highlight so
  /// the selected metric stays legible in dark mode.
  Widget _metricCard({
    required double width,
    required int index,
    required String label,
    required num value,
    required String Function(num value) format,
    required String exact,
    required TrendDelta delta,
    required String supporting,
    required List<double> spark,
    required Color sparkColor,
    Widget? footer,
    String? supportingExact,
  }) {
    final highlighted = _overviewHighlightedCard == index;
    return OfSummaryCard(
      width: width,
      highlight: highlighted,
      onTap: () => setState(() => _overviewHighlightedCard = index),
      label: label,
      value: value,
      format: format,
      exact: exact,
      badgeText: delta.text,
      badgeUp: delta.up,
      badgeTone: delta.tone,
      supporting: supporting,
      supportingExact: supportingExact,
      footer:
          footer ??
          Align(
            alignment: Alignment.centerRight,
            child: OfSparkBars(
              color: highlighted
                  ? Colors.white.withValues(alpha: 0.85)
                  : sparkColor,
              values: spark,
            ),
          ),
    );
  }

  /// Width of one card so a row of [columns] cards plus [gap] gutters fills the
  /// available space without a fixed pixel width that could clip the figure.
  double _metricWidth(double maxWidth, int columns, double gap) {
    if (columns <= 1) return maxWidth;
    return (maxWidth - gap * (columns - 1)) / columns;
  }

  Widget _profitTrendCard(OverviewMonth data) {
    final p = context.palette;
    final series = _profitSeries();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: ofCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.t('Profit trend'),
            style: ofText(
              size: 16,
              weight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.t('Gross vs net profit · all time'),
            style: ofText(size: 11.5, color: p.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendDot(p, p.primary, context.l10n.t('Gross profit')),
              _legendDot(p, AppColors.green, context.l10n.t('Net profit')),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 240,
            child: ProfitTrendChart(
              months: series,
              highlightIndex: series.indexWhere(
                (m) =>
                    m.month.year == data.month.year &&
                    m.month.month == data.month.month,
              ),
            ),
          ),
        ],
      ),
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

  Widget _emptyOverview(AppPalette p) {
    final name =
        '${overviewMonthAbbr[_overviewMonth.month - 1]} ${_overviewMonth.year}';
    return AppEmptyState(
      title: context.l10n
          .t('No sales recorded in {v1}')
          .replaceAll('{v1}', name),
      subtitle: context.l10n.t('Try a different month or check your filters.'),
      icon: Icons.receipt_long_outlined,
    );
  }

  /// Sparkline values for the six months ending at the selected month.
  List<double> _spark(double Function(OverviewMonth) pick) {
    final series = _overviewSeries();
    final index = series.indexWhere(
      (m) =>
          m.month.year == _overviewMonth.year &&
          m.month.month == _overviewMonth.month,
    );
    if (index < 0) return List<double>.filled(7, 0.12);
    final start = math.max(0, index - 6);
    final window = series.sublist(start, index + 1);
    final max = window.fold<double>(0, (m, x) => math.max(m, pick(x)));
    if (max <= 0) return List<double>.filled(window.length, 0.12);
    return [
      for (final m in window) (pick(m) / max).clamp(0.08, 1.0).toDouble(),
    ];
  }

  /// The selected year with real revenue, COGS, units, transactions and the
  /// operation fee computed from the shop's rules.
  ///
  /// Before the API responds there is no series at all — the cards show a
  /// skeleton and the chart draws nothing, rather than a designed year of
  /// numbers the shop never made.
  List<OverviewMonth> _overviewSeries() {
    if (_vm.months.isEmpty) return const [];

    return _vm.yearMonths(_overviewMonth.year).map((m) {
      final month = m.month.month;
      return OverviewMonth(
        month: m.month,
        revenue: m.inflow,
        cogsValue: _vm.cogsFor(month).toDouble(),
        operationFee: m.operationFee,
        unitsSold: _vm.unitsFor(month),
        transactions: _vm.txnsFor(month),
      );
    }).toList();
  }

  /// Months that actually sold something, oldest first. Empty months are
  /// dropped so the profit trend starts at the first real month instead of
  /// drawing a flat line across months with no profit.
  List<OverviewMonth> _profitSeries() {
    if (_vm.months.isEmpty) return const [];
    return _overviewSeries()
        .where((m) => m.revenue > 0 && m.transactions > 0)
        .toList();
  }

  String _money(num value) {
    final abs = value.abs();
    if (abs >= 1000000) {
      return 'MMK ${(value / 1000000).toStringAsFixed(1)}M';
    }
    return ofMoney(value, digits: 0);
  }

  /// The counting formatter for a card whose final figure is [target].
  ///
  /// It picks the notation from the destination, not the in-flight value, so a
  /// count from zero to eight million reads `MMK 0.0M … MMK 8.0M` instead of
  /// switching from `MMK 999,999` to `MMK 1.0M` halfway up.
  String Function(num) _moneyCounter(num target) {
    if (target.abs() >= 1000000) {
      return (v) => 'MMK ${(v / 1000000).toStringAsFixed(1)}M';
    }
    return (v) => ofMoney(v, digits: 0);
  }

  Future<void> _pickOverviewMonth() async {
    final picked = await showMonthPicker(
      context: context,
      initialMonth: _overviewMonth,
      firstMonth: _firstMonth,
      lastMonth: _lastMonth,
    );
    if (picked != null && mounted) {
      final newMonth = DateTime(picked.year, picked.month);
      setState(() => _overviewMonth = newMonth);
      if (newMonth.year != _vm.selectedYear) {
        _vm.load(year: newMonth.year);
      }
    }
  }
}

/// Placeholder for the Overview cards while the first response is in flight.
///
/// Only the four headline cards load up front, so the skeleton draws four and
/// the grid does not jump when the real figures land.
class _OverviewSkeleton extends StatelessWidget {
  final int columns;
  const _OverviewSkeleton({required this.columns});

  @override
  Widget build(BuildContext context) {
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
                      SkeletonBox(width: 96, height: 12, radius: 4),
                      SizedBox(height: 12),
                      SkeletonBox(width: 140, height: 26, radius: 6),
                      SizedBox(height: 10),
                      SkeletonBox(width: 120, height: 11, radius: 4),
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

/// One row in the hidden secondary breakdown.
class _SecondaryMetric {
  final String label;
  final String value;
  final TrendDelta delta;
  final String note;

  const _SecondaryMetric({
    required this.label,
    required this.value,
    required this.delta,
    required this.note,
  });
}

/// The compact mini-tile used inside the secondary drawer.
///
/// Deliberately smaller and quieter than the four headline cards: a label and
/// trend pill on top, the figure, then a one-line note. It mirrors the compact
/// reference tiles rather than reusing the full KPI card.
class _SecondaryMetricTile extends StatelessWidget {
  final double width;
  final _SecondaryMetric metric;

  const _SecondaryMetricTile({required this.width, required this.metric});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  metric.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ofText(
                    size: 11,
                    weight: FontWeight.w500,
                    color: p.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _MiniDeltaBadge(delta: metric.delta),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metric.value,
              maxLines: 1,
              style: ofText(
                size: 14.5,
                weight: FontWeight.w700,
                color: p.textPrimary,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            metric.note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ofText(size: 10.5, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Tiny trend pill for a secondary tile.
class _MiniDeltaBadge extends StatelessWidget {
  final TrendDelta delta;

  const _MiniDeltaBadge({required this.delta});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (background, foreground) = switch (delta.tone) {
      OfBadgeTone.danger => (p.dangerBg, p.dangerFg),
      OfBadgeTone.success => (p.successBg, p.successFg),
      OfBadgeTone.neutral => (p.chipBg, p.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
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
            style: ofText(
              size: 10,
              weight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

