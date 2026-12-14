import 'package:flutter/material.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/date_bi_table.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/product_bi_table.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/sale_bi_table.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';

/// Insights: the same sales data seen from three perspectives.
///
/// * **Product** — a wide, grouped table comparing products across pricing,
///   inventory, customers, logistics and performance. UI-only for now.
/// * **Sale** — the same grouped table, one row per transaction
///   ([SaleBiTable]).
/// * **Date** — one row per selling day, with a seven-group breakdown of what
///   happened that day ([DateBiTable]).
///
/// All three tabs share the dashboard's grouped table chrome — date filter,
/// column picker and PDF/Excel export — so the perspectives read as one report.
class SalesReportsScreen extends StatefulWidget {
  /// Which tab opens first. 0 = Product, 1 = Sale, 2 = Date.
  final int initialTab;

  const SalesReportsScreen({super.key, this.initialTab = 0});

  static Route<void> route({int initialTab = 0}) {
    return AppPageTransitions.fadeSlide<void>(
      SalesReportsScreen(initialTab: initialTab),
    );
  }

  @override
  State<SalesReportsScreen> createState() => _SalesReportsScreenState();
}

class _SalesReportsScreenState extends State<SalesReportsScreen>
    with SingleTickerProviderStateMixin {
  static const int _tabCount = 3;

  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: _tabCount,
      initialIndex: widget.initialTab.clamp(0, _tabCount - 1).toInt(),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            AppScreenTopBar(
              title: context.l10n.t('Insights'),
              showMenuButton: false,
              showBackButton: true,
            ),
            Material(
              color: p.surface,
              child: TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: p.primary,
                unselectedLabelColor: p.textSecondary,
                indicatorColor: p.primary,
                tabs: [
                  Tab(text: context.l10n.t('Product')),
                  Tab(text: context.l10n.t('Sale')),
                  Tab(text: context.l10n.t('Date')),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: const [
                  ProductBiTable(),
                  SaleBiTable(),
                  DateBiTable(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
