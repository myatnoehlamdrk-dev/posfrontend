import 'dart:convert';

import 'package:posfrontend/core/extensions/number_extensions.dart';
import 'package:posfrontend/features/dashboard/domain/entities/bi_table_page.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/date_bi_repository.dart';

/// Builds the Date perspective from the live daily, sales and line reports.
///
/// * `/dashboard/tables/daily-sales` — one row per selling day with revenue,
///   discount, quantity, COGS and profit.
/// * `/dashboard/tables/sales` — the day's transactions, used for the payment
///   split because the sale carries the final total and the method.
/// * `/dashboard/tables/sale-lines` — the receipt lines used to fill in the
///   per-day product winners and the per-product sold counts.
/// * `/dashboard/tables/products` — only its total, for the catalog size.
///
/// Customer identity, tax, payment status, returns, day-level expenses and
/// historical stock levels are not collected by the POS, so those columns stay
/// blank rather than being guessed.
class DateBiRepositoryImpl implements DateBiRepository {
  final DashboardRepository _dashboard;

  DateBiRepositoryImpl({required DashboardRepository dashboard})
    : _dashboard = dashboard;

  static const int _perPage = 100;
  static const int _maxPages = 50;
  static const String _dailyEndpoint = '/dashboard/tables/daily-sales';
  static const String _saleEndpoint = '/dashboard/tables/sales';
  static const String _lineEndpoint = '/dashboard/tables/sale-lines';
  static const String _productEndpoint = '/dashboard/tables/products';

  /// Cached catalog size; every page needs the same number and the product
  /// table only carries it in its pagination metadata.
  int? _catalogTotal;

  @override
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25}) async {
    final daysTable = await _dashboard.getTable(
      endpoint: _dailyEndpoint,
      page: page,
      perPage: perPage,
    );
    final days = daysTable.rows;

    if (days.isEmpty) {
      return BiTablePage(
        rows: const [],
        page: daysTable.page,
        lastPage: daysTable.lastPage,
        total: daysTable.total,
      );
    }

    // The sale and line tables only need the days on this page, so the
    // request is narrowed to that date window instead of the whole history.
    final dates = [
      for (final day in days)
        if (_dateKey(day.text('date')).isNotEmpty) _dateKey(day.text('date')),
    ]..sort();
    final firstDate = dates.isEmpty ? null : dates.first;
    final lastDate = dates.isEmpty ? null : dates.last;

    final totalProductsFuture = _totalProductsCached();
    final salesFuture = firstDate == null
        ? Future.value(const <DashboardTableRow>[])
        : _rowsInRange(_saleEndpoint, firstDate, lastDate!);
    final linesFuture = firstDate == null
        ? Future.value(const <DashboardTableRow>[])
        : _rowsInRange(_lineEndpoint, firstDate, lastDate!);

    final sales = await salesFuture;
    final lines = await linesFuture;
    final totalProducts = await totalProductsFuture;

    final salesByDay = _groupSales(sales);
    final linesByDay = _groupLines(lines);

    return BiTablePage(
      rows: [
        for (final day in days)
          _buildRow(
            day,
            salesByDay[day.text('date')] ?? _DaySales(),
            linesByDay[day.text('date')] ?? _DayLines(),
            totalProducts,
          ),
      ],
      page: daysTable.page,
      lastPage: daysTable.lastPage,
      total: daysTable.total,
    );
  }

  @override
  Future<List<Map<String, String>>> fetchAllRows() async {
    // Start the four reads together: each one is a separate HTTP round trip.
    final daysFuture = _allRows(_dailyEndpoint);
    final salesFuture = _allRows(_saleEndpoint);
    final linesFuture = _allRows(_lineEndpoint);
    final productsFuture = _totalProductsCached();

    final days = await daysFuture;
    final sales = await salesFuture;
    final lines = await linesFuture;
    final totalProducts = await productsFuture;

    final salesByDay = _groupSales(sales);
    final linesByDay = _groupLines(lines);

    return [
      for (final day in days)
        _buildRow(
          day,
          salesByDay[day.text('date')] ?? _DaySales(),
          linesByDay[day.text('date')] ?? _DayLines(),
          totalProducts,
        ),
    ];
  }

  Map<String, _DaySales> _groupSales(List<DashboardTableRow> sales) {
    final salesByDay = <String, _DaySales>{};
    for (final sale in sales) {
      final date = _dateKey(sale.text('date'));
      if (date.isEmpty) continue;
      salesByDay.putIfAbsent(date, () => _DaySales()).add(sale);
    }
    return salesByDay;
  }

  Map<String, _DayLines> _groupLines(List<DashboardTableRow> lines) {
    final linesByDay = <String, _DayLines>{};
    for (final line in lines) {
      final date = _dateKey(line.text('date_time'));
      if (date.isEmpty) continue;
      linesByDay.putIfAbsent(date, () => _DayLines()).add(line);
    }
    return linesByDay;
  }

  Future<int> _totalProductsCached() async {
    final cached = _catalogTotal;
    if (cached != null) return cached;

    final total = await _totalProducts();
    _catalogTotal = total;
    return total;
  }

  /// Rows for [endpoint] between two `YYYY-MM-DD` bounds, paged to the end.
  Future<List<DashboardTableRow>> _rowsInRange(
    String endpoint,
    String startDate,
    String endDate,
  ) async {
    final rows = <DashboardTableRow>[];
    var page = 1;

    while (page <= _maxPages) {
      final table = await _dashboard.getTable(
        endpoint: endpoint,
        page: page,
        perPage: _perPage,
        query: {'start_date': startDate, 'end_date': endDate},
      );
      rows.addAll(table.rows);
      if (table.rows.isEmpty || page >= table.lastPage) break;
      page++;
    }

    return rows;
  }

  /// The catalog size, read from the pagination metadata so only one product
  /// row travels over the wire.
  Future<int> _totalProducts() async {
    final table = await _dashboard.getTable(
      endpoint: _productEndpoint,
      page: 1,
      perPage: 1,
    );
    return table.total;
  }

  Future<List<DashboardTableRow>> _allRows(String endpoint) async {
    final rows = <DashboardTableRow>[];
    var page = 1;

    while (page <= _maxPages) {
      final table = await _dashboard.getTable(
        endpoint: endpoint,
        page: page,
        perPage: _perPage,
      );
      rows.addAll(table.rows);
      if (table.rows.isEmpty || page >= table.lastPage) break;
      page++;
    }

    return rows;
  }

  Map<String, String> _buildRow(
    DashboardTableRow day,
    _DaySales sales,
    _DayLines lines,
    int totalProducts,
  ) {
    final date = day.text('date');
    final transactions = day.integer('txns');
    final units = day.integer('total_qty');
    final net = day.number('net_revenue');
    final discount = day.number('discount');
    final gross = day.number('gross_sales');
    final profit = day.number('gross_profit');

    return {
      // A. Daily summary
      'date': date,
      'totalSales': _amount(net),
      'transactions': _amount(transactions),
      'units': _amount(units),
      // One sale is one customer in this dataset, but identity is not stored.
      'customers': '',
      'aov': transactions > 0 ? _amount(net / transactions) : '',
      'profit': _amount(profit),
      // B. Revenue breakdown
      'gross': _amount(gross),
      'discounts': _amount(discount),
      'tax': '',
      'net': _amount(net),
      // C. Product performance
      'totalProduct': _amount(totalProducts),
      'totalSoldCount': lines.soldCountsJson,
      'bestSeller': lines.bestSeller,
      'topRevenue': lines.topRevenue,
      'lowestSeller': lines.lowestSeller,
      'productsSold': _amount(lines.distinctProducts),
      'newProducts': '',
      // D. Customer activity
      'newCustomers': '',
      'returningCustomers': '',
      'topCustomerGroup': '',
      'topLocation': '',
      'avgQty': transactions > 0
          ? (units / transactions).toStringAsFixed(2)
          : '',
      // E. Payment overview
      'cashTxns': _amount(sales.cashTransactions),
      'mobileTxns': _amount(sales.mobileTransactions),
      'cardTxns': _amount(sales.cardTransactions),
      'pendingPayments': '',
      'failedPayments': '',
      // F. Inventory activity
      'lowStock': '',
      'outOfStock': '',
      'restocked': '',
      'restockedQty': '',
      'adjustment': '',
      // G. Returns and expenses
      'returnedTxns': '',
      'returnedProducts': '',
      'refundAmount': '',
      'dailyExpenses': '',
      'transportExpenses': '',
      // No day-level expense/refund ledger is exposed, so net equals the
      // gross profit the daily report already computed.
      'netDailyProfit': _amount(profit),
    };
  }

  static String _dateKey(String raw) {
    if (raw.length >= 10) return raw.substring(0, 10);
    return raw;
  }

  static String _amount(num value) =>
      value.isFinite ? value.round().withCommas() : '';
}

/// Per-day payment split computed from the transactions. A sale carries the
/// final total and the method, so this stays reconcilable with the day's net
/// revenue even when a sale-level discount makes the line totals differ by a
/// rounding unit.
class _DaySales {
  int cashTransactions = 0;
  int mobileTransactions = 0;
  int cardTransactions = 0;

  void add(DashboardTableRow sale) {
    final method = sale.text('pay_method').toLowerCase();
    if (method.isEmpty) return;

    if (method == 'cash') {
      cashTransactions++;
      return;
    }

    if (method.contains('mobile')) {
      mobileTransactions++;
    } else if (method.contains('card')) {
      cardTransactions++;
    }
  }
}

/// Per-day aggregates computed from the receipt lines.
class _DayLines {
  final Map<String, ({int qty, double revenue})> _products = {};

  int get distinctProducts => _products.length;

  /// The day's products as a compact JSON object keyed by product name, e.g.
  /// `{"Lotion":6,"T Shirt":3}`. Sorted by quantity so the biggest sellers
  /// lead both on screen and in the export.
  String get soldCountsJson {
    if (_products.isEmpty) return '';
    final entries = _products.entries.toList()
      ..sort((a, b) {
        final byQty = b.value.qty.compareTo(a.value.qty);
        if (byQty != 0) return byQty;
        return a.key.compareTo(b.key);
      });
    return jsonEncode({
      for (final entry in entries) entry.key: entry.value.qty,
    });
  }

  void add(DashboardTableRow line) {
    final name = line.text('name').trim();
    final qty = line.integer('quantity');
    final revenue = line.number('line_total');

    if (name.isEmpty) return;

    final current = _products[name] ?? (qty: 0, revenue: 0.0);
    _products[name] = (
      qty: current.qty + qty,
      revenue: current.revenue + revenue,
    );
  }

  String get bestSeller {
    if (_products.isEmpty) return '';
    final entries = _products.entries.toList()
      ..sort((a, b) {
        final byQty = b.value.qty.compareTo(a.value.qty);
        if (byQty != 0) return byQty;
        return b.value.revenue.compareTo(a.value.revenue);
      });
    final top = entries.first;
    return '${top.key} · ${top.value.qty} '
        '${top.value.qty == 1 ? 'unit' : 'units'}';
  }

  String get topRevenue {
    if (_products.isEmpty) return '';
    final entries = _products.entries.toList()
      ..sort((a, b) => b.value.revenue.compareTo(a.value.revenue));
    final top = entries.first;
    return '${top.key} · ${top.value.revenue.round().withCommas()}';
  }

  String get lowestSeller {
    if (_products.isEmpty) return '';
    final minQty = _products.values
        .map((value) => value.qty)
        .reduce((a, b) => a < b ? a : b);
    final names = [
      for (final entry in _products.entries)
        if (entry.value.qty == minQty) entry.key,
    ]..sort();

    if (names.length > 1) {
      final plural = minQty == 1 ? 'unit' : 'units';
      return 'Tie · ${names.length} products at $minQty $plural';
    }
    return '${names.first} · $minQty ${minQty == 1 ? 'unit' : 'units'}';
  }
}
