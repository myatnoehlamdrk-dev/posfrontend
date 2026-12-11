import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:posfrontend/core/extensions/number_extensions.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_tables.dart';
import 'package:posfrontend/features/dashboard/presentation/screens/dashboard_table_screen.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/dashboard_view_model.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';

const _azuraPurple = Color(0xFF6C47FF);
const _azuraPurpleLight = Color(0xFFF1EEFF);
const _azuraText = Color(0xFF111827);
const _azuraMuted = Color(0xFF6B7280);
const _azuraBorder = Color(0xFFECEEF5);
const _azuraEmerald = Color(0xFF22C55E);
const _azuraAmber = Color(0xFFF59E0B);
const _azuraRose = Color(0xFFEF4444);

/// Compact mobile dashboard matching the Azura reference density.
///
/// App bar and bottom navigation stay with `AppShell`; this widget owns only the
/// scrollable body content. Desktop continues to use the full dashboard.
class AzuraMobileDashboard extends StatelessWidget {
  const AzuraMobileDashboard({
    super.key,
    required this.viewModel,
    required this.palette,
    required this.onNewSale,
    required this.onRestock,
  });

  final DashboardViewModel viewModel;
  final AppPalette palette;
  final VoidCallback onNewSale;
  final VoidCallback onRestock;

  @override
  Widget build(BuildContext context) {
    final d = viewModel.data;
    if (d == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AzuraHero(
          d: d,
          viewModel: viewModel,
          onViewSales: () => Navigator.of(
            context,
          ).push(DashboardTableScreen.route(spec: DashboardTables.sales)),
        ),
        const SizedBox(height: 10),
        _AzuraKpis(d: d, viewModel: viewModel, onRestock: onRestock),
        const SizedBox(height: 10),
        _AzuraStockStatus(stats: d.stats),
        const SizedBox(height: 10),
        _AzuraMonthlySales(viewModel: viewModel, palette: palette),
        const SizedBox(height: 10),
        _AzuraCategoryAllocation(d: d),
        const SizedBox(height: 10),
        _AzuraProductTrend(d: d),
        const SizedBox(height: 10),
        _AzuraQuantitySold(items: _quantitySoldItems(d, viewModel)),
        const SizedBox(height: 10),
        _AzuraLowStock(viewModel: viewModel, onRestock: onRestock),
        const SizedBox(height: 10),
        _AzuraProductsNotSold(viewModel: viewModel),
        const SizedBox(height: 10),
        _AzuraRecentActivity(viewModel: viewModel),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// shared styling

class _AzuraCard extends StatelessWidget {
  const _AzuraCard({
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _azuraBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A111827),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
          BoxShadow(
            color: Color(0x05111827),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _AzuraCardTitle extends StatelessWidget {
  const _AzuraCardTitle(this.title, {this.trailing, this.action});

  final String title;
  final Widget? trailing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 5,
        children: [
          if (title.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _azuraText,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ?trailing,
          ?action,
        ],
      ),
    );
  }
}

class _AzuraEmpty extends StatelessWidget {
  const _AzuraEmpty(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(fontSize: 11, color: _azuraMuted),
        ),
      ),
    );
  }
}

class _AzuraViewAll extends StatelessWidget {
  const _AzuraViewAll({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Text(
        '${context.l10n.t('View all')} ›',
        maxLines: 1,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: _azuraPurple,
        ),
      ),
    );
  }
}

class _AzuraPill extends StatelessWidget {
  const _AzuraPill(
    this.label, {
    required this.background,
    required this.foreground,
    this.border,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// hero

class _AzuraHero extends StatelessWidget {
  const _AzuraHero({
    required this.d,
    required this.viewModel,
    required this.onViewSales,
  });

  final DashboardEntity d;
  final DashboardViewModel viewModel;
  final VoidCallback onViewSales;

  @override
  Widget build(BuildContext context) {
    final trend = viewModel.trends?.revenue;
    final percent = trend?.percent;
    final down = trend?.direction == TrendDirection.down;
    final series =
        viewModel.sparklines[MetricTrendKey.revenue]?.isNotEmpty == true
        ? viewModel.sparklines[MetricTrendKey.revenue]!
        : d.monthSummary.revenue.series;
    final trendColor = percent == null
        ? _azuraMuted
        : percent < 0
        ? _azuraRose
        : _azuraEmerald;
    final trendBg = percent == null
        ? const Color(0xFFF3F4F6)
        : percent < 0
        ? const Color(0xFFFFF1F2)
        : const Color(0xFFECFDF5);
    final trendLabel = percent == null
        ? context.l10n.t('No comparison yet')
        : '${down ? '↓' : '↑'} ${percent.toStringAsFixed(1)}% '
              '${context.l10n.t('vs last mo')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2DAFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A111827),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
        gradient: const LinearGradient(
          colors: [Color(0xFFEFEAFF), Color(0xFFF7F5FF), Colors.white],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: _azuraPurple,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${context.l10n.t('Total Sales')} · 12m',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _azuraMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: RichText(
                    text: TextSpan(
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: _azuraText,
                        letterSpacing: -0.5,
                        height: 1,
                      ),
                      children: [
                        TextSpan(
                          text: 'MMK ',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _azuraMuted,
                          ),
                        ),
                        TextSpan(text: d.stats.totalSales.withCommas()),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: trendBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: trendColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    trendLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: trendColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: onViewSales,
                child: Text(
                  '${context.l10n.t('View sales')} ›',
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _azuraPurple,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 84,
                height: 36,
                child: CustomPaint(painter: _AzuraSparklinePainter(series)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Path _smoothPath(List<Offset> points) {
  final result = Path();
  var first = true;
  for (final sample in CatmullRomSpline(points).generateSamples()) {
    if (first) {
      result.moveTo(sample.value.dx, sample.value.dy);
      first = false;
    } else {
      result.lineTo(sample.value.dx, sample.value.dy);
    }
  }
  return result;
}

class _AzuraSparklinePainter extends CustomPainter {
  const _AzuraSparklinePainter(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final w = size.width;
    final h = size.height;
    final data = values.isEmpty ? const [0.0, 1.0, 1.0, 0.0] : values;
    final min = data.reduce(math.min);
    final max = data.reduce(math.max);
    final range = (max - min).abs() < 0.0001 ? 1.0 : max - min;

    Offset pointAt(int i, double value) {
      final x = data.length == 1 ? w / 2 : w * i / (data.length - 1);
      final y = h - ((value - min) / range) * (h - 4) - 2;
      return Offset(x, y.clamp(0.0, h).toDouble());
    }

    final points = <Offset>[];
    for (var i = 0; i < data.length; i++) {
      final pt = pointAt(i, data[i]);
      points.add(pt);
    }

    final line = points.length < 4
        ? (Path()
            ..moveTo(points.first.dx, points.first.dy)
            ..lineTo(points.last.dx, points.last.dy))
        : _smoothPath(points);

    final fill = Path.from(line)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    final shader = const LinearGradient(
      colors: [Color(0x33DC2626), Color(0x00FFFFFF)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(fill, Paint()..shader = shader);

    final strokeShader = const LinearGradient(
      colors: [Color(0xFFC81E1E), _azuraPurple],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(
      line,
      Paint()
        ..shader = strokeShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final last = pointAt(data.length - 1, data.last);
    canvas.drawCircle(last, 2.6, Paint()..color = Colors.white);
    canvas.drawCircle(
      last,
      2.6,
      Paint()
        ..color = const Color(0xFFB91C1C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _AzuraSparklinePainter oldDelegate) =>
      oldDelegate.values != values;
}

// ---------------------------------------------------------------------------
// KPIs

class _AzuraKpis extends StatelessWidget {
  const _AzuraKpis({
    required this.d,
    required this.viewModel,
    required this.onRestock,
  });

  final DashboardEntity d;
  final DashboardViewModel viewModel;
  final VoidCallback onRestock;

  @override
  Widget build(BuildContext context) {
    final s = d.stats;
    final monthOrders = d.monthSummary.orders.current;
    final dayOfMonth = DateTime.now().day.clamp(1, 31);
    final ordersPerDay = monthOrders > 0 ? monthOrders / dayOfMonth : 0.0;
    final itemsPerOrder = monthOrders > 0
        ? d.monthSummary.itemsSold.current / monthOrders
        : 0.0;
    final inStock = s.inStock;
    final low = s.lowStock;
    final out = s.outStock;
    final total = s.totalProducts;
    double share(int value) => total <= 0 ? 0 : value / total;

    final cards = <Widget>[
      _AzuraKpiCard(
        title: context.l10n.t('Total Products'),
        value: total.withCommas(),
        pill: '${s.lowStock} ${context.l10n.t('low')}',
        pillBg: const Color(0xFFFFFBEB),
        pillFg: _azuraAmber,
        pillBorder: const Color(0xFFFDE68A),
        action: context.l10n.t('View'),
        onTap: () => Navigator.of(
          context,
        ).push(DashboardTableScreen.route(spec: DashboardTables.products)),
        bottom: Column(
          children: [
            SizedBox(
              height: 6,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: _AzuraStockBar(
                  inStock: inStock,
                  lowStock: low,
                  outStock: out,
                  total: total,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _AzuraTinyStat(
                  '${s.inStock} ${context.l10n.t('In')}',
                  _azuraEmerald,
                ),
                _AzuraTinyStat(
                  '${s.lowStock} ${context.l10n.t('Low')}',
                  _azuraAmber,
                ),
                _AzuraTinyStat(
                  '${s.outStock} ${context.l10n.t('Out')}',
                  _azuraRose,
                ),
              ],
            ),
          ],
        ),
      ),
      _AzuraKpiCard(
        title: context.l10n.t('Out of Stock'),
        value: out.withCommas(),
        pill: null,
        valueSuffix: context.l10n.t('items'),
        action: context.l10n.t('Restock'),
        actionColor: _azuraRose,
        onTap: onRestock,
        bottom: Column(
          children: [
            SizedBox(
              height: 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: share(out).clamp(0.0, 1.0),
                  backgroundColor: const Color(0xFFF3F4F6),
                  valueColor: const AlwaysStoppedAnimation<Color>(_azuraRose),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _AzuraTinyStat(
                  '${(share(out) * 100).toStringAsFixed(0)}% out',
                  _azuraText,
                  bold: true,
                ),
                _AzuraTinyStat(context.l10n.t('Needs action'), _azuraMuted),
              ],
            ),
          ],
        ),
      ),
      _AzuraKpiCard(
        title: context.l10n.t('Total Orders'),
        value: s.salesCount.withCommas(),
        pill: _azuraTrendLabel(viewModel.trends?.orders),
        pillBg: _azuraTrendBg(viewModel.trends?.orders),
        pillFg: _azuraTrendFg(viewModel.trends?.orders),
        pillBorder: _azuraTrendFg(
          viewModel.trends?.orders,
        ).withValues(alpha: 0.30),
        right:
            '${ordersPerDay.toStringAsFixed(1)} ${context.l10n.t('orders / day')}',
      ),
      _AzuraKpiCard(
        title: context.l10n.t('Avg. Order Value'),
        value: s.avgOrderValue.withCommas(),
        valuePrefix: 'MMK ',
        pill: _azuraTrendLabel(viewModel.trends?.avgOrderValue),
        pillBg: _azuraTrendBg(viewModel.trends?.avgOrderValue),
        pillFg: _azuraTrendFg(viewModel.trends?.avgOrderValue),
        pillBorder: _azuraTrendFg(
          viewModel.trends?.avgOrderValue,
        ).withValues(alpha: 0.30),
        right:
            '${itemsPerOrder.toStringAsFixed(2)} ${context.l10n.t('items / order')}',
      ),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.3,
      children: cards,
    );
  }
}

String? _azuraTrendLabel(TrendEntity? trend) {
  final percent = trend?.percent;
  if (trend == null || percent == null) return null;
  final arrow = switch (trend.direction) {
    TrendDirection.up => '↑',
    TrendDirection.down => '↓',
    TrendDirection.flat => '→',
  };
  return '$arrow ${percent.abs().toStringAsFixed(1)}%';
}

Color _azuraTrendBg(TrendEntity? trend) {
  final percent = trend?.percent;
  if (percent == null || percent == 0) return const Color(0xFFF3F4F6);
  return percent < 0 ? const Color(0xFFFFF1F2) : const Color(0xFFECFDF5);
}

Color _azuraTrendFg(TrendEntity? trend) {
  final percent = trend?.percent;
  if (percent == null || percent == 0) return _azuraMuted;
  return percent < 0 ? _azuraRose : _azuraEmerald;
}

class _AzuraStockBar extends StatelessWidget {
  const _AzuraStockBar({
    required this.inStock,
    required this.lowStock,
    required this.outStock,
    required this.total,
  });

  final int inStock;
  final int lowStock;
  final int outStock;
  final int total;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        double share(int value) => total <= 0 ? 0 : value / total;
        return ColoredBox(
          color: const Color(0xFFF3F4F6),
          child: Row(
            children: [
              Container(width: width * share(inStock), color: _azuraEmerald),
              Container(width: width * share(lowStock), color: _azuraAmber),
              Container(width: width * share(outStock), color: _azuraRose),
            ],
          ),
        );
      },
    );
  }
}

class _AzuraTinyStat extends StatelessWidget {
  const _AzuraTinyStat(this.label, this.color, {this.bold = false});

  final String label;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 9.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: color,
        ),
      ),
    );
  }
}

class _AzuraKpiCard extends StatelessWidget {
  const _AzuraKpiCard({
    required this.title,
    required this.value,
    this.valuePrefix,
    this.valueSuffix,
    this.pill,
    this.pillBg = const Color(0xFFF3F4F6),
    this.pillFg = _azuraMuted,
    this.pillBorder,
    this.right,
    this.action,
    this.actionColor = _azuraPurple,
    this.onTap,
    this.bottom,
  });

  final String title;
  final String value;
  final String? valuePrefix;
  final String? valueSuffix;
  final String? pill;
  final Color pillBg;
  final Color pillFg;
  final Color? pillBorder;
  final String? right;
  final String? action;
  final Color actionColor;
  final VoidCallback? onTap;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return _AzuraCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _azuraMuted,
                  ),
                ),
              ),
              if (pill != null && pill!.isNotEmpty) ...[
                const SizedBox(width: 4),
                _AzuraPill(
                  pill!,
                  background: pillBg,
                  foreground: pillFg,
                  border: pillBorder,
                ),
              ],
              if (pill == null && right == null && action == null)
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: _azuraRose,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (valuePrefix != null)
                Text(
                  valuePrefix!,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: _azuraMuted,
                  ),
                ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: _azuraText,
                      letterSpacing: -0.3,
                      height: 1,
                    ),
                  ),
                ),
              ),
              if (valueSuffix != null) ...[
                const SizedBox(width: 3),
                Text(
                  valueSuffix!,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: _azuraMuted,
                  ),
                ),
              ],
              if (right == null && action != null && pill == null)
                const SizedBox.shrink(),
            ],
          ),
          const Spacer(),
          ?bottom,
          if (right != null)
            Text(
              right!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 9.5, color: _azuraMuted),
            ),
          if (right == null && action != null) ...[
            if (bottom != null) const SizedBox(height: 3),
            GestureDetector(
              onTap: onTap,
              child: Text(
                '$action ›',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: actionColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// stock

class _AzuraStockStatus extends StatefulWidget {
  const _AzuraStockStatus({required this.stats});

  final DashboardStatsEntity stats;

  @override
  State<_AzuraStockStatus> createState() => _AzuraStockStatusState();
}

class _AzuraStockStatusState extends State<_AzuraStockStatus> {
  bool _package = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.stats;
    late final int total;
    late final int inStock;
    late final int low;
    late final int out;
    if (_package) {
      total = s.totalPackages;
      inStock = s.packagesInStock;
      low = s.packagesLowStock;
      out = s.packagesOutStock;
    } else {
      total = s.totalProducts;
      inStock = s.inStock;
      low = s.lowStock;
      out = s.outStock;
    }

    final rows = [
      _StockRow(
        label: context.l10n.t('In Stock'),
        count: inStock,
        pct: total <= 0 ? 0 : inStock * 100 / total,
        color: _azuraEmerald,
        icon: Icons.check_rounded,
      ),
      _StockRow(
        label: context.l10n.t('Low Stock'),
        count: low,
        pct: total <= 0 ? 0 : low * 100 / total,
        color: _azuraAmber,
        icon: Icons.warning_amber_rounded,
      ),
      _StockRow(
        label: context.l10n.t('Out of Stock'),
        count: out,
        pct: total <= 0 ? 0 : out * 100 / total,
        color: _azuraRose,
        icon: Icons.close_rounded,
      ),
    ];

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            '',
            trailing: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _AzuraSegmentedButton(
                      label: context.l10n.t('Product Stock'),
                      selected: !_package,
                      onTap: () => setState(() => _package = false),
                    ),
                  ),
                  Expanded(
                    child: _AzuraSegmentedButton(
                      label: context.l10n.t('Package Stock'),
                      selected: _package,
                      onTap: () => setState(() => _package = true),
                    ),
                  ),
                ],
              ),
            ),
            action: _AzuraViewAll(
              onTap: () => Navigator.of(context).push(
                DashboardTableScreen.route(spec: DashboardTables.products),
              ),
            ),
          ),
          // Title is rendered inside the segmented header on this card; keep the
          // card title widget out of the way on narrow screens.
          for (final row in rows) ...[
            SizedBox(
              height: 28,
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: row.color.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(row.icon, size: 13, color: row.color),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 78,
                    child: Text(
                      row.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF374151),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (row.pct / 100).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: const Color(0xFFF3F4F6),
                        valueColor: AlwaysStoppedAnimation<Color>(row.color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 58,
                    child: Text(
                      '${row.count}  ${row.pct.toStringAsFixed(1)}%',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _azuraText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
          ],
        ],
      ),
    );
  }
}

class _StockRow {
  const _StockRow({
    required this.label,
    required this.count,
    required this.pct,
    required this.color,
    required this.icon,
  });

  final String label;
  final int count;
  final double pct;
  final Color color;
  final IconData icon;
}

class _AzuraSegmentedButton extends StatelessWidget {
  const _AzuraSegmentedButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? _azuraText : _azuraMuted,
                ),
              ),
            ),
            if (badge != null && badge!.isNotEmpty) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: _azuraPurpleLight,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge!,
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: _azuraPurple,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// monthly sales

class _AzuraMonthlySales extends StatefulWidget {
  const _AzuraMonthlySales({required this.viewModel, required this.palette});

  final DashboardViewModel viewModel;
  final AppPalette palette;

  @override
  State<_AzuraMonthlySales> createState() => _AzuraMonthlySalesState();
}

class _AzuraMonthlySalesState extends State<_AzuraMonthlySales> {
  int? _selectedMonth;

  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    var years = vm.years.isEmpty ? [DateTime.now().year] : [...vm.years];
    if (!years.contains(vm.selectedYear)) {
      years = [vm.selectedYear, ...years];
    }
    years.sort();

    final monthly = vm.monthlySales;
    final totals = [
      for (var month = 1; month <= 12; month++)
        monthly
            .where((m) => m.month == month)
            .fold<int>(0, (sum, m) => sum + m.total)
            .toDouble(),
    ];
    final maxTotal = totals.fold<double>(0, math.max);
    final selected = _selectedMonth;
    final selectedInfo = selected == null
        ? context.l10n.t('Tap a bar for breakdown')
        : '${_monthNames[selected - 1]} · MMK '
              '${(monthly.where((m) => m.month == selected).fold<int>(0, (sum, m) => sum + m.total)).withCommas()}';

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            context.l10n.t('Monthly Sales'),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: vm.selectedYear,
                  isDense: true,
                  icon: const Icon(Icons.arrow_drop_down, size: 16),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF374151),
                  ),
                  items: years
                      .map(
                        (year) => DropdownMenuItem<int>(
                          value: year,
                          child: Text('$year'),
                        ),
                      )
                      .toList(),
                  onChanged: (year) {
                    if (year == null || year == vm.selectedYear) return;
                    vm.loadMonthlySales(year: year);
                  },
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              selectedInfo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 10.5, color: _azuraMuted),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 155,
            child: _AzuraMonthlyChart(
              totals: totals,
              scale: maxTotal <= 0 ? 1.0 : maxTotal,
              selectedMonth: _selectedMonth,
              monthNames: _monthNames,
              onTap: (month) => setState(
                () => _selectedMonth = _selectedMonth == month ? null : month,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AzuraMonthlyChart extends StatelessWidget {
  const _AzuraMonthlyChart({
    required this.totals,
    required this.scale,
    required this.selectedMonth,
    required this.monthNames,
    required this.onTap,
  });

  final List<double> totals;
  final double scale;
  final int? selectedMonth;
  final List<String> monthNames;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final axisMax = scale <= 0 ? 1.0 : scale;
    final yTicks = [
      _compactNumber(axisMax),
      _compactNumber(axisMax * 0.75),
      _compactNumber(axisMax * 0.5),
      _compactNumber(axisMax * 0.25),
      '0',
    ];

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final tick in yTicks)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Text(
                          tick,
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: _azuraMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _AzuraGridPainter()),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < 12; i++) ...[
                            Expanded(
                              child: GestureDetector(
                                onTap: () => onTap(i + 1),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: totals[i] <= 0
                                          ? Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 1,
                                                  ),
                                              child: Align(
                                                alignment:
                                                    Alignment.bottomCenter,
                                                child: Container(
                                                  height: 3,
                                                  decoration: BoxDecoration(
                                                    color: _azuraPurpleLight,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          3,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            )
                                          : FractionallySizedBox(
                                              alignment: Alignment.bottomCenter,
                                              heightFactor:
                                                  (totals[i] / axisMax)
                                                      .clamp(0.0, 1.0)
                                                      .toDouble(),
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 400,
                                                ),
                                                curve: Curves.easeOutCubic,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 1,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: selectedMonth == i + 1
                                                      ? _azuraPurple
                                                      : const Color(0xFFD8CEFF),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (i < 11) const SizedBox(width: 3),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 32),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 12; i++)
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            monthNames[i],
                            maxLines: 1,
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: _azuraMuted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AzuraGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFF3F4F6)
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      final x = size.width * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    paint.color = const Color(0xFFD1D5DB);
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String _compactNumber(double value) {
  if (value.abs() >= 1000000) {
    return '${_trimDecimal(value / 1000000)}M';
  }
  if (value.abs() >= 1000) {
    return '${_trimDecimal(value / 1000)}k';
  }
  return _trimDecimal(value);
}

String _trimDecimal(double value) {
  final fixed = value.toStringAsFixed(1);
  return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
}

// ---------------------------------------------------------------------------
// allocation

class _AzuraCategoryAllocation extends StatelessWidget {
  const _AzuraCategoryAllocation({required this.d});

  final DashboardEntity d;

  static const _colors = [
    _azuraPurple,
    Color(0xFF14B8A6),
    _azuraRose,
    _azuraAmber,
    _azuraEmerald,
    Color(0xFF3B82F6),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
  ];

  @override
  Widget build(BuildContext context) {
    final items = d.categoryDistribution;
    final total = items.fold<int>(0, (sum, e) => sum + e.productCount);
    final slices = [
      for (var i = 0; i < items.length; i++)
        _DonutSlice(
          fraction: total == 0 ? 0 : items[i].productCount / total,
          color: _colors[i % _colors.length],
        ),
    ];

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            context.l10n.t('Product Allocation by Category'),
            action: _AzuraViewAll(
              onTap: () => Navigator.of(context).push(
                DashboardTableScreen.route(spec: DashboardTables.products),
              ),
            ),
          ),
          if (items.isEmpty)
            SizedBox(
              height: 150,
              child: _AzuraEmpty(context.l10n.t('No category data')),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 108,
                  height: 108,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(108, 108),
                        painter: _AzuraDonutPainter(slices),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${d.stats.totalProducts}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _azuraText,
                              height: 1,
                            ),
                          ),
                          Text(
                            context.l10n.t('Products'),
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              color: _azuraMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 116,
                    child: Scrollbar(
                      child: ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (context, i) {
                          final item = items[i];
                          return Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _colors[i % _colors.length],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item.category.isEmpty
                                      ? context.l10n.t('Uncategorized')
                                      : item.category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    color: _azuraMuted,
                                  ),
                                ),
                              ),
                              Text(
                                '${item.productCount}',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _azuraText,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DonutSlice {
  const _DonutSlice({required this.fraction, required this.color});

  final double fraction;
  final Color color;
}

class _AzuraDonutPainter extends CustomPainter {
  const _AzuraDonutPainter(this.slices);

  final List<_DonutSlice> slices;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(8);
    var start = -math.pi / 2;
    final total = slices.fold<double>(0, (sum, s) => sum + s.fraction);
    if (total <= 0) return;
    for (final slice in slices) {
      final sweep = (slice.fraction / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = slice.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _AzuraDonutPainter oldDelegate) =>
      oldDelegate.slices != slices;
}

// ---------------------------------------------------------------------------
// trend + quantity

class _AzuraProductTrend extends StatefulWidget {
  const _AzuraProductTrend({required this.d});

  final DashboardEntity d;

  @override
  State<_AzuraProductTrend> createState() => _AzuraProductTrendState();
}

enum _AzuraTrendTab { most, least, none }

class _AzuraProductTrendState extends State<_AzuraProductTrend> {
  _AzuraTrendTab _tab = _AzuraTrendTab.most;

  @override
  Widget build(BuildContext context) {
    final items = switch (_tab) {
      _AzuraTrendTab.most => widget.d.mostBought,
      _AzuraTrendTab.least => widget.d.leastBought,
      _AzuraTrendTab.none => widget.d.noBought,
    };

    final accent = switch (_tab) {
      _AzuraTrendTab.most => _azuraEmerald,
      _AzuraTrendTab.least => _azuraAmber,
      _AzuraTrendTab.none => _azuraMuted,
    };

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            context.l10n.t('Product Trend'),
            action: _AzuraPill(
              switch (_tab) {
                _AzuraTrendTab.most => context.l10n.t('Top Sellers'),
                _AzuraTrendTab.least => context.l10n.t('Slow Movers'),
                _AzuraTrendTab.none => context.l10n.t('0 Sales'),
              },
              background: accent.withValues(alpha: 0.10),
              foreground: accent,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _AzuraSegmentedButton(
                    label: context.l10n.t('Most Bought'),
                    selected: _tab == _AzuraTrendTab.most,
                    onTap: () => setState(() => _tab = _AzuraTrendTab.most),
                  ),
                ),
                Expanded(
                  child: _AzuraSegmentedButton(
                    label: context.l10n.t('Least Bought'),
                    selected: _tab == _AzuraTrendTab.least,
                    onTap: () => setState(() => _tab = _AzuraTrendTab.least),
                  ),
                ),
                Expanded(
                  child: _AzuraSegmentedButton(
                    label: context.l10n.t('No Sales'),
                    selected: _tab == _AzuraTrendTab.none,
                    onTap: () => setState(() => _tab = _AzuraTrendTab.none),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            SizedBox(
              height: 80,
              child: _AzuraEmpty(context.l10n.t('Nothing to show')),
            )
          else
            for (var i = 0; i < math.min(4, items.length); i++) ...[
              _AzuraTrendRow(item: items[i], accent: accent),
              if (i < math.min(4, items.length) - 1) const SizedBox(height: 5),
            ],
        ],
      ),
    );
  }
}

class _AzuraTrendRow extends StatelessWidget {
  const _AzuraTrendRow({required this.item, required this.accent});

  final ProductItemEntity item;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Icon(item.icon, size: 13, color: _azuraMuted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name.isEmpty ? context.l10n.t('Untitled') : item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _azuraText,
                    height: 1.1,
                  ),
                ),
                Text(
                  item.sold.isEmpty ? context.l10n.t('No details') : item.sold,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    color: _azuraMuted,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          _AzuraPill(
            item.sold.isEmpty ? context.l10n.t('View') : item.sold,
            background: Colors.white,
            foreground: accent,
            border: accent.withValues(alpha: 0.2),
          ),
        ],
      ),
    );
  }
}

List<CategoryQuantityEntity> _quantitySoldItems(
  DashboardEntity d,
  DashboardViewModel viewModel,
) {
  final result = [...d.categoryQuantity];
  final known = {
    for (final item in result)
      item.category.trim().isEmpty
          ? 'uncategorized'
          : item.category.trim().toLowerCase(),
  };
  for (final name in viewModel.shopCategoryNames) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) continue;
    final key = trimmed.toLowerCase();
    if (!known.add(key)) continue;
    result.add(CategoryQuantityEntity(category: trimmed, totalQuantity: 0));
  }
  return result;
}

class _AzuraQuantitySold extends StatelessWidget {
  const _AzuraQuantitySold({required this.items});

  final List<CategoryQuantityEntity> items;

  @override
  Widget build(BuildContext context) {
    final maxQty = items.isEmpty
        ? 1.0
        : items
              .map((e) => e.totalQuantity.toDouble())
              .fold<double>(0, math.max);
    final scale = maxQty <= 0 ? 1.0 : maxQty;
    final average = items.isEmpty
        ? 0.0
        : items.fold<int>(0, (sum, e) => sum + e.totalQuantity) / items.length;

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            context.l10n.t('Quantity Sold by Category'),
            action: _AzuraPill(
              context.l10n.t('By Quantity'),
              background: const Color(0xFFF9FAFB),
              foreground: const Color(0xFF374151),
              border: const Color(0xFFE5E7EB),
            ),
          ),
          if (items.isEmpty)
            SizedBox(
              height: 100,
              child: _AzuraEmpty(context.l10n.t('No sales data')),
            )
          else
            _AzuraQuantitySoldBody(
              items: items,
              scale: scale,
              average: average,
            ),
        ],
      ),
    );
  }
}

class _AzuraQuantitySoldBody extends StatelessWidget {
  const _AzuraQuantitySoldBody({
    required this.items,
    required this.scale,
    required this.average,
  });

  final List<CategoryQuantityEntity> items;
  final double scale;
  final double average;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const labelWidth = 74.0;
        final averageFactor = (average / scale).clamp(0.0, 1.0).toDouble();
        final averageLeft =
            labelWidth +
            ((width - 102).clamp(0.0, double.infinity).toDouble() *
                averageFactor);
        final maxCategory = items
            .map((e) => e.totalQuantity.toDouble())
            .fold<double>(0, math.max);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 2),
              child: Column(
                children: [
                  for (final item in items) ...[
                    _AzuraQuantityRow(
                      item: item,
                      scale: scale,
                      active: item.totalQuantity.toDouble() == maxCategory,
                      maxCategory: maxCategory,
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
            Positioned(
              left: averageLeft.clamp(0.0, width).toDouble(),
              top: 0,
              bottom: 0,
              child: _AzuraDashedLine(
                label: '${context.l10n.t('Avg')} ${average.toStringAsFixed(1)}',
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AzuraQuantityRow extends StatelessWidget {
  const _AzuraQuantityRow({
    required this.item,
    required this.scale,
    required this.active,
    required this.maxCategory,
  });

  final CategoryQuantityEntity item;
  final double scale;
  final bool active;
  final double maxCategory;

  @override
  Widget build(BuildContext context) {
    final factor = (item.totalQuantity / scale).clamp(0.0, 1.0).toDouble();
    final barColor = active ? _azuraPurple : const Color(0xFFD8CEFF);

    return Row(
      children: [
        SizedBox(
          width: 74,
          child: Text(
            item.category.isEmpty
                ? context.l10n.t('Uncategorized')
                : item.category,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _azuraMuted,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 20,
            padding: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(4),
            ),
            child: LayoutBuilder(
              builder: (context, innerConstraints) {
                const valueWidth = 28.0;
                const valueGap = 8.0;
                final available =
                    (innerConstraints.maxWidth - valueWidth - valueGap)
                        .clamp(0.0, innerConstraints.maxWidth)
                        .toDouble();
                final barWidth = (available * factor).clamp(0.0, available);
                return Row(
                  children: [
                    Container(
                      width: barWidth,
                      height: 20,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: valueGap),
                    SizedBox(
                      width: valueWidth,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${item.totalQuantity}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _azuraText,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _AzuraDashedLine extends StatelessWidget {
  const _AzuraDashedLine({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _AzuraDashedLinePainter()),
          ),
          Positioned(
            top: -4,
            left: -28,
            width: 56,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                color: Colors.white,
                child: Text(
                  label,
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: _azuraMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AzuraDashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF9CA3AF)
      ..strokeWidth = 1;
    var y = 0.0;
    while (y < size.height) {
      canvas.drawLine(
        Offset(0, y),
        Offset(0, (y + 4).clamp(0, size.height).toDouble()),
        paint,
      );
      y += 8;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// tables

class _AzuraLowStock extends StatelessWidget {
  const _AzuraLowStock({required this.viewModel, required this.onRestock});

  final DashboardViewModel viewModel;
  final VoidCallback onRestock;

  @override
  Widget build(BuildContext context) {
    final page = viewModel.tablePreviews['lowStockItems'];
    final rows = page?.rows ?? const <DashboardTableRow>[];
    final loaded = viewModel.previewsLoaded;
    final shown = rows.take(5).toList();

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            context.l10n.t('Low Stock Alerts'),
            trailing: _AzuraPill(
              '${page?.total ?? shown.length} '
              '${context.l10n.t('items')}',
              background: const Color(0xFFFFFBEB),
              foreground: _azuraAmber,
              border: const Color(0xFFFDE68A),
            ),
            action: _AzuraViewAll(
              onTap: () => Navigator.of(context).push(
                DashboardTableScreen.route(
                  spec: DashboardTables.lowStock,
                  query: const {'low': 1},
                ),
              ),
            ),
          ),
          if (!loaded)
            const SizedBox(
              height: 60,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (shown.isEmpty)
            SizedBox(
              height: 60,
              child: _AzuraEmpty(context.l10n.t('Nothing to show')),
            )
          else
            for (var i = 0; i < shown.length; i++) ...[
              _AzuraLowStockRow(row: shown[i], onRestock: onRestock),
              if (i < shown.length - 1)
                const Divider(height: 1, color: Color(0xFFF3F4F6)),
            ],
        ],
      ),
    );
  }
}

class _AzuraLowStockRow extends StatelessWidget {
  const _AzuraLowStockRow({required this.row, required this.onRestock});

  final DashboardTableRow row;
  final VoidCallback onRestock;

  @override
  Widget build(BuildContext context) {
    final stock = row.integer('stock');
    final name = row.text('name');
    final category = row.text('category');
    final urgent = stock <= 1;
    final pillColor = urgent ? _azuraRose : _azuraAmber;
    final pillBg = urgent ? const Color(0xFFFFF1F2) : const Color(0xFFFFFBEB);

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Icon(
              Icons.inventory_2_outlined,
              size: 13,
              color: _azuraMuted,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? context.l10n.t('Untitled') : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _azuraText,
                    height: 1.1,
                  ),
                ),
                if (category.isNotEmpty)
                  Text(
                    category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      color: _azuraMuted,
                      height: 1.1,
                    ),
                  ),
              ],
            ),
          ),
          _AzuraPill(
            '$stock ${context.l10n.t('left')}',
            background: pillBg,
            foreground: pillColor,
            border: pillColor.withValues(alpha: 0.25),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRestock,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${context.l10n.t('Restock')} →',
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: _azuraEmerald,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AzuraProductsNotSold extends StatelessWidget {
  const _AzuraProductsNotSold({required this.viewModel});

  final DashboardViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final page = viewModel.tablePreviews['productsNotSold'];
    final rows = page?.rows ?? const <DashboardTableRow>[];
    final loaded = viewModel.previewsLoaded;

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            context.l10n.t('Products Not Sold'),
            trailing: _AzuraPill(
              '${page?.rows.length ?? 0}',
              background: const Color(0xFFF3F4F6),
              foreground: const Color(0xFF374151),
            ),
            action: _AzuraViewAll(
              onTap: () => Navigator.of(context).push(
                DashboardTableScreen.route(spec: DashboardTables.noBought),
              ),
            ),
          ),
          if (!loaded)
            const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (rows.isEmpty)
            SizedBox(
              height: 80,
              child: _AzuraEmpty(context.l10n.t('Nothing to show')),
            )
          else ...[
            SizedBox(height: 155, child: _AzuraScatterPlot(rows: rows)),
            const SizedBox(height: 8),
            const _AzuraScatterLegend(),
          ],
        ],
      ),
    );
  }
}

class _AzuraScatterPlot extends StatelessWidget {
  const _AzuraScatterPlot({required this.rows});

  final List<DashboardTableRow> rows;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 155,
      child: CustomPaint(painter: _AzuraScatterPainter(rows)),
    );
  }
}

class _AzuraScatterPainter extends CustomPainter {
  const _AzuraScatterPainter(this.rows);

  final List<DashboardTableRow> rows;

  static const _refWidth = 340.0;
  static const _refHeight = 165.0;
  static const _maxDays = 90.0;
  static const _maxStock = 45.0;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _refWidth;
    final sy = size.height / _refHeight;
    final plot = Rect.fromLTRB(34 * sx, 14 * sy, 325 * sx, 138 * sy);

    final gridPaint = Paint()
      ..color = const Color(0xFFECEEF5)
      ..strokeWidth = 1;
    final darkGridPaint = Paint()
      ..color = const Color(0xFFD1D5DB)
      ..strokeWidth = 1;

    for (final y in [14, 45, 76, 107, 138]) {
      canvas.drawLine(
        Offset(plot.left, y * sy),
        Offset(plot.right, y * sy),
        y == 138 ? darkGridPaint : gridPaint,
      );
    }
    canvas.drawLine(
      Offset(plot.left, plot.top),
      Offset(plot.left, plot.bottom),
      darkGridPaint,
    );
    canvas.drawLine(
      Offset(34 * sx, plot.top),
      Offset(34 * sx, plot.bottom),
      gridPaint,
    );
    for (final x in [106, 178, 250]) {
      canvas.drawLine(
        Offset(x * sx, plot.top),
        Offset(x * sx, plot.bottom),
        gridPaint,
      );
    }

    // Axis ticks.
    _text(
      canvas,
      '45',
      Offset(24 * sx, 48 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.right,
    );
    _text(
      canvas,
      '30',
      Offset(24 * sx, 79 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.right,
    );
    _text(
      canvas,
      '15',
      Offset(24 * sx, 110 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.right,
    );
    _text(
      canvas,
      '0',
      Offset(24 * sx, 141 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.right,
    );
    _text(
      canvas,
      'Stock',
      Offset(9 * sx, 76 * sy),
      9 * sy,
      _azuraMuted,
      rotate: -math.pi / 2,
    );
    _text(
      canvas,
      '0d',
      Offset(34 * sx - 4, 150 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.center,
    );
    _text(
      canvas,
      '30d',
      Offset(106 * sx, 150 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.center,
    );
    _text(
      canvas,
      '60d',
      Offset(178 * sx, 150 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.center,
    );
    _text(
      canvas,
      '90d',
      Offset(250 * sx, 150 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.center,
    );
    _text(
      canvas,
      'Days idle',
      Offset(180 * sx, 162 * sy - 4),
      9 * sy,
      _azuraMuted,
      align: TextAlign.center,
      bold: true,
    );

    final points = <_ScatterPoint>[];
    for (final row in rows) {
      final days = row.integer('days_idle').clamp(0, 120).toDouble();
      final stock = row.integer('stock').clamp(0, 500).toDouble();
      points.add(_ScatterPoint(days: days, stock: stock));
    }

    for (final point in points) {
      final clampedDays = point.days.clamp(0.0, _maxDays).toDouble();
      final clampedStock = point.stock.clamp(0.0, _maxStock).toDouble();
      var cx = plot.left + (clampedDays / _maxDays) * plot.width;
      var cy = plot.bottom - (clampedStock / _maxStock) * plot.height;
      final radius = (math.sqrt(point.stock / _maxStock) * 18).clamp(3.0, 26.0);
      cx = cx.clamp(plot.left + radius, plot.right - radius).toDouble();
      cy = cy.clamp(plot.top + radius, plot.bottom - radius).toDouble();

      final dead = point.days >= 45;
      final risk = point.days >= 36;
      final color = dead
          ? const Color(0xFFDC2626)
          : risk
          ? const Color(0xFFD97706)
          : const Color(0xFFD97706);
      final strokeColor = dead
          ? const Color(0xFF991B1B)
          : const Color(0xFFD97706);

      if (dead) {
        canvas.drawCircle(
          Offset(cx, cy),
          radius + 12,
          Paint()..color = const Color(0xFFDC2626).withValues(alpha: 0.10),
        );
      }
      canvas.drawCircle(
        Offset(cx, cy),
        radius * sx.clamp(0.75, 1.25),
        Paint()..color = color.withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        radius * sx.clamp(0.75, 1.25),
        Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
    }

    // No product-name annotations: clusters stay readable without clutter.
    // Axis labels above remain; product names live in the View All table.
  }

  void _text(
    Canvas canvas,
    String value,
    Offset offset,
    double fontSize,
    Color color, {
    TextAlign align = TextAlign.left,
    bool bold = false,
    double rotate = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: 150);
    canvas.save();
    if (rotate != 0) {
      canvas.translate(offset.dx, offset.dy);
      canvas.rotate(rotate);
      canvas.translate(-offset.dx, -offset.dy);
    }
    final dx = switch (align) {
      TextAlign.center => -painter.width / 2,
      TextAlign.right => -painter.width,
      _ => 0.0,
    };
    painter.paint(canvas, offset + Offset(dx, 0));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AzuraScatterPainter oldDelegate) =>
      oldDelegate.rows != rows;
}

class _ScatterPoint {
  const _ScatterPoint({required this.days, required this.stock});

  final double days;
  final double stock;
}

class _AzuraScatterLegend extends StatelessWidget {
  const _AzuraScatterLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        _legendDot(const Color(0xFFF59E0B).withValues(alpha: 0.5), '<36d'),
        _legendDot(const Color(0xFFD97706).withValues(alpha: 0.5), '36d+ risk'),
        _legendDot(const Color(0xFFEF4444).withValues(alpha: 0.5), '45d+ dead'),
        _legendDot(Colors.transparent, 'Size = Stock', border: _azuraMuted),
      ],
    );
  }

  Widget _legendDot(Color color, String label, {Color? border}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: border == null ? null : Border.all(color: border),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            color: const Color(0xFF4B5563),
          ),
        ),
      ],
    );
  }
}

class _AzuraRecentActivity extends StatefulWidget {
  const _AzuraRecentActivity({required this.viewModel});

  final DashboardViewModel viewModel;

  @override
  State<_AzuraRecentActivity> createState() => _AzuraRecentActivityState();
}

class _AzuraRecentActivityState extends State<_AzuraRecentActivity> {
  bool _sales = true;

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final salesPage = vm.tablePreviews['recentSales'];
    final productsPage = vm.tablePreviews['recentProducts'];
    final sales = (salesPage?.rows ?? const <DashboardTableRow>[]).take(4);
    final products = (productsPage?.rows ?? const <DashboardTableRow>[]).take(
      4,
    );

    return _AzuraCard(
      child: Column(
        children: [
          _AzuraCardTitle(
            '',
            trailing: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _AzuraSegmentedButton(
                      label: context.l10n.t('Recent Sales'),
                      selected: _sales,
                      onTap: () => setState(() => _sales = true),
                      badge:
                          '${salesPage?.total ?? salesPage?.rows.length ?? 0}',
                    ),
                  ),
                  Expanded(
                    child: _AzuraSegmentedButton(
                      label: context.l10n.t('Recent Products'),
                      selected: !_sales,
                      onTap: () => setState(() => _sales = false),
                    ),
                  ),
                ],
              ),
            ),
            action: _AzuraViewAll(
              onTap: () => Navigator.of(context).push(
                DashboardTableScreen.route(
                  spec: _sales
                      ? DashboardTables.sales
                      : DashboardTables.products,
                ),
              ),
            ),
          ),
          if (_sales) ...[
            if (sales.isEmpty)
              SizedBox(
                height: 50,
                child: _AzuraEmpty(context.l10n.t('Nothing to show')),
              )
            else
              for (final row in sales) _AzuraRecentSaleRow(row: row),
          ] else ...[
            if (products.isEmpty)
              SizedBox(
                height: 50,
                child: _AzuraEmpty(context.l10n.t('Nothing to show')),
              )
            else
              for (final row in products) _AzuraRecentProductRow(row: row),
          ],
        ],
      ),
    );
  }
}

class _AzuraRecentSaleRow extends StatelessWidget {
  const _AzuraRecentSaleRow({required this.row});

  final DashboardTableRow row;

  @override
  Widget build(BuildContext context) {
    final amount = row.number('price');
    final payment = row.text('pay_method').isEmpty
        ? 'Cash'
        : row.text('pay_method');
    final paid = payment.toLowerCase().contains('cash')
        ? _azuraEmerald
        : _azuraMuted;

    return Container(
      height: 44,
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _azuraBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Text(
              row.id.isEmpty ? '•' : row.id,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: _azuraMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MMK ${amount.round().withCommas()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _azuraText,
                    height: 1.1,
                  ),
                ),
                Text(
                  '${row.integer('product_count')} '
                  '${row.integer('product_count') == 1 ? context.l10n.t('item') : context.l10n.t('items')}'
                  ' · ${row.text('date')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    color: _azuraMuted,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          _AzuraPill(
            payment,
            background: Colors.white,
            foreground: paid,
            border: const Color(0xFFE5E7EB),
          ),
        ],
      ),
    );
  }
}

class _AzuraRecentProductRow extends StatelessWidget {
  const _AzuraRecentProductRow({required this.row});

  final DashboardTableRow row;

  @override
  Widget build(BuildContext context) {
    final stock = row.integer('stock');
    final name = row.text('name');
    final category = row.text('category');
    final created = row.text('created_at');
    final createdShort = created.length >= 10
        ? created.substring(0, 10)
        : created;

    return Container(
      height: 44,
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _azuraBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Text(
              row.id.isEmpty ? '•' : row.id,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: _azuraMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? context.l10n.t('Untitled') : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _azuraText,
                    height: 1.1,
                  ),
                ),
                Text(
                  [
                    if (category.isNotEmpty) category,
                    if (createdShort.isNotEmpty) createdShort,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    color: _azuraMuted,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: stock <= 5 ? _azuraAmber : _azuraEmerald,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '$stock',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _azuraText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
