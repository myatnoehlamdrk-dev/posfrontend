import 'package:posfrontend/core/extensions/number_extensions.dart';
import 'package:posfrontend/features/dashboard/domain/entities/bi_table_page.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/sale_bi_repository.dart';

/// Builds the Sale Intelligence rows from the live sales table.
///
/// * `/dashboard/tables/sales` — one row per transaction with its voucher,
///   date/time, cashier, line summary, total and payment method. The payload
///   also carries an `items` array, which is summed into the subtotal.
///
/// Anything without a real source is left empty. In particular:
/// * tax is not stored by the POS;
/// * the sales table does not expose a customer id/group/location, and the
///   demo data only carries the placeholder name "Customer";
/// * payment status and returns are not recorded, so their columns stay blank.
class SaleBiRepositoryImpl implements SaleBiRepository {
  final DashboardRepository _dashboard;

  SaleBiRepositoryImpl({required DashboardRepository dashboard})
    : _dashboard = dashboard;

  static const int _perPage = 100;
  static const int _maxPages = 50;
  static const String _salesEndpoint = '/dashboard/tables/sales';

  @override
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25}) async {
    final table = await _dashboard.getTable(
      endpoint: _salesEndpoint,
      page: page,
      perPage: perPage,
    );

    return BiTablePage(
      rows: [for (final sale in table.rows) _buildRow(sale)],
      page: table.page,
      lastPage: table.lastPage,
      total: table.total,
    );
  }

  @override
  Future<List<Map<String, String>>> fetchAllRows() async {
    final sales = await _allSales();
    return [for (final sale in sales) _buildRow(sale)];
  }

  Future<List<DashboardTableRow>> _allSales() async {
    final rows = <DashboardTableRow>[];
    var page = 1;

    while (page <= _maxPages) {
      final table = await _dashboard.getTable(
        endpoint: _salesEndpoint,
        page: page,
        perPage: _perPage,
      );
      rows.addAll(table.rows);
      if (table.rows.isEmpty || page >= table.lastPage) break;
      page++;
    }

    return rows;
  }

  Map<String, String> _buildRow(DashboardTableRow sale) {
    final quantity = sale.integer('product_count');
    final total = sale.number('price');
    final subtotal = _subtotal(sale);
    // `price` is the grand total after a sale-level discount, so the subtotal
    // minus it is the discount that was taken at the till.
    final discount = subtotal == null ? null : subtotal - total;
    final averageUnitPrice = quantity > 0 ? total / quantity : null;

    return {
      'id': sale.id,
      'invoice': sale.text('voucher_no'),
      'date': sale.text('date'),
      'time': sale.text('time'),
      'cashier': sale.text('user'),
      'products': sale.text('products'),
      'quantity': quantity.withCommas(),
      'lineCount': sale.integer('line_count').withCommas(),
      'avgUnitPrice': _amount(averageUnitPrice),
      'subtotal': _amount(subtotal),
      'discount': discount == null ? '' : _amount(discount),
      // Tax is applied at the till but not persisted anywhere.
      'tax': '',
      'total': _amount(total),
      // COGS and profit are only reported per day, not per transaction.
      'cogs': '',
      'profit': '',
      // The sales table has no customer id/group/location, and the only name
      // recorded in the demo data is the placeholder "Customer".
      'customerName': '',
      'customerId': '',
      'customerGroup': '',
      'location': '',
      'paymentMethod': sale.text('pay_method'),
      // Every stored sale is completed; there is no status column.
      'paymentStatus': '',
      // Period-level metrics are filled in by the table over the rows it is
      // actually showing, so a date filter changes them too.
      'aov': '',
      'growth': '',
      // Returns are not recorded, so a rate cannot be computed.
      'returnRate': '',
    };
  }

  /// Sum of the line subtotals in the sale's `items` array. Older payloads may
  /// omit the array, in which case the subtotal is unknown rather than zero.
  double? _subtotal(DashboardTableRow sale) {
    final items = sale.data['items'];
    if (items is! List || items.isEmpty) return null;

    var total = 0.0;
    for (final item in items) {
      if (item is! Map) continue;
      final value = item['subtotal'];
      total += value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '') ?? 0;
    }
    return total;
  }

  static String _amount(double? value) {
    if (value == null || !value.isFinite) return '';
    return value.round().withCommas();
  }
}
