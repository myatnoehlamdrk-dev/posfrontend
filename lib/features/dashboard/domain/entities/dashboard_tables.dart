import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';

/// Stable identity for a dashboard summary tile.
///
/// `MetricEntity.label` used to double as the routing key, so the summary tile
/// and its table were matched on shared English wording — and translating that
/// wording would have broken the "View all" link. The label is now free to be
/// copy; this is what navigation switches on.
enum DashboardTableKey { products, inStock, lowStock, sales }

/// The tables reachable from the dashboard's "View all" links.
///
/// Each [DashboardTableSpec] pairs an endpoint with the columns the user asked
/// for, so the request and the code can be read side by side. Adding a column
/// is a one-line change here and nothing else.
class DashboardTableSpec {
  final String title;
  final String endpoint;
  final List<TableColumn> columns;

  /// Shown under the title. The stock tables need it: a variant product is one
  /// row per variant, so the row count is larger than the product count on the
  /// card that opened it, and without this the table looks like a mismatch.
  final String? note;

  /// Lets the toolbar scope the table to a calendar day range. Only the sales
  /// table has a meaningful date dimension, so only it opts in.
  final bool showDateRangeFilter;

  /// Shows the product's photo in place of the leading row number.
  ///
  /// The stock tables are the product-identification case: a photo tells a
  /// cashier which item is running low faster than a position in the list,
  /// which carries no meaning of its own. Row numbers stay on the other tables,
  /// where they are a useful count.
  final bool showThumbnail;

  /// Adds a PDF/Excel download control to the table toolbar. The three finance
  /// report tables opt in; the dashboard tables stay read-only.
  final bool showExport;

  const DashboardTableSpec({
    required this.title,
    required this.endpoint,
    required this.columns,
    this.note,
    this.showDateRangeFilter = false,
    this.showThumbnail = false,
    this.showExport = false,
  });

  double get totalWidth =>
      columns.fold<double>(0, (sum, column) => sum + column.width) +
      _cellPadding * 2 * columns.length;
}

const double _cellPadding = 14;

class DashboardTables {
  const DashboardTables._();

  /// Total Products: product name, stock, category, package, who created, when.
  static const products = DashboardTableSpec(
    title: 'Total Products',
    endpoint: '/dashboard/tables/products',
    columns: [
      TableColumn(label: 'Product Name', width: 210, jsonKey: 'name'),
      TableColumn(
        label: 'Stock',
        width: 80,
        jsonKey: 'stock',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(label: 'Category', width: 130, jsonKey: 'category'),
      TableColumn(label: 'Package', width: 130, jsonKey: 'package'),
      TableColumn(label: 'Created By', width: 140, jsonKey: 'created_by'),
      TableColumn(
        label: 'Created',
        width: 150,
        jsonKey: 'created_at',
        kind: TableValueKind.dateTime,
      ),
    ],
  );

  static const inStock = DashboardTableSpec(
    title: 'In Stock',
    endpoint: '/dashboard/tables/stock',
    note: 'One row per variant. In stock means more than 5 left.',
    columns: _variantColumns,
  );

  static const lowStock = DashboardTableSpec(
    title: 'Low Stock',
    endpoint: '/dashboard/tables/stock',
    note: 'One row per variant. Low stock means 1 to 5 left.',
    columns: _variantColumns,
    showThumbnail: true,
  );

  /// In Stock and Low Stock read the same rows; the low-stock table adds
  /// `low=1` as a query parameter.
  static const List<TableColumn> _variantColumns = [
    TableColumn(label: 'Product Name', width: 200, jsonKey: 'name'),
    TableColumn(label: 'Size', width: 90, jsonKey: 'size'),
    TableColumn(label: 'Color', width: 90, jsonKey: 'color'),
    TableColumn(
      label: 'Stock',
      width: 80,
      jsonKey: 'stock',
      align: TableColumnAlign.right,
      kind: TableValueKind.number,
    ),
    TableColumn(label: 'Category', width: 140, jsonKey: 'category'),
  ];

  /// Total Sales: date, sale id, the products in the sale with their
  /// quantities, how many items were sold, the price, how it was paid, who rang
  /// it up, and the time.
  static const sales = DashboardTableSpec(
    title: 'Total Sales',
    endpoint: '/dashboard/tables/sales',
    showDateRangeFilter: true,
    columns: [
      TableColumn(
        label: 'Date',
        width: 100,
        jsonKey: 'date',
        kind: TableValueKind.date,
      ),
      TableColumn(
        label: 'Time',
        width: 70,
        jsonKey: 'time',
        kind: TableValueKind.time,
      ),
      TableColumn(label: 'Sale ID', width: 190, jsonKey: 'voucher_no'),
      TableColumn(
        label: 'Products In Sale',
        width: 300,
        jsonKey: 'products',
        wrap: true,
      ),
      TableColumn(
        label: 'Items',
        width: 70,
        jsonKey: 'product_count',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Price',
        width: 110,
        jsonKey: 'price',
        align: TableColumnAlign.right,
        kind: TableValueKind.currency,
      ),
      TableColumn(label: 'Payment', width: 100, jsonKey: 'pay_method'),
      TableColumn(label: 'Sold By', width: 140, jsonKey: 'user'),
    ],
  );

  /// Finance-style daily summary: one row per sale day, with transaction and
  /// quantity counts, gross-to-net money, COGS/profit, the day's top payment
  /// method and a completion flag.
  static const dailySales = DashboardTableSpec(
    title: 'Daily Sales',
    endpoint: '/dashboard/tables/daily-sales',
    showDateRangeFilter: true,
    showExport: true,
    columns: [
      TableColumn(
        label: 'Date',
        width: 110,
        jsonKey: 'date',
        kind: TableValueKind.date,
      ),
      TableColumn(
        label: 'Invoice / Txns',
        width: 110,
        jsonKey: 'txns',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Total Qty',
        width: 90,
        jsonKey: 'total_qty',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Gross Sales (MMK)',
        width: 140,
        jsonKey: 'gross_sales',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Discount (MMK)',
        width: 130,
        jsonKey: 'discount',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Net Revenue (MMK)',
        width: 150,
        jsonKey: 'net_revenue',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'COGS (MMK)',
        width: 130,
        jsonKey: 'cogs',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Gross Profit (MMK)',
        width: 150,
        jsonKey: 'gross_profit',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(label: 'Top Payment', width: 120, jsonKey: 'top_payment'),
      TableColumn(label: 'Status', width: 100, jsonKey: 'status'),
    ],
  );

  /// Per-product performance for the selected period: units, revenue, share,
  /// transaction presence, margin and the stock still on hand.
  static const productPerformance = DashboardTableSpec(
    title: 'Product Performance',
    endpoint: '/dashboard/tables/product-performance',
    showDateRangeFilter: true,
    showExport: true,
    columns: [
      TableColumn(label: 'SKU', width: 100, jsonKey: 'sku'),
      TableColumn(
        label: 'Product Name',
        width: 200,
        jsonKey: 'name',
        wrap: true,
      ),
      TableColumn(label: 'Category', width: 120, jsonKey: 'category'),
      TableColumn(
        label: 'Unit Price (MMK)',
        width: 130,
        jsonKey: 'unit_price',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Units Sold',
        width: 90,
        jsonKey: 'units_sold',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(label: 'Txn Presence', width: 150, jsonKey: 'txn_presence'),
      TableColumn(
        label: 'Revenue (MMK)',
        width: 140,
        jsonKey: 'revenue',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Sales Share (%)',
        width: 110,
        jsonKey: 'sales_share',
        align: TableColumnAlign.right,
      ),
      TableColumn(
        label: 'COGS (MMK)',
        width: 130,
        jsonKey: 'cogs',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Profit (MMK)',
        width: 130,
        jsonKey: 'profit',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Margin (%)',
        width: 100,
        jsonKey: 'margin',
        align: TableColumnAlign.right,
      ),
      TableColumn(
        label: 'Stock Left',
        width: 90,
        jsonKey: 'stock_left',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
    ],
  );

  /// Line-level receipts: every item sold, with its voucher, cashier, payment
  /// method and the sale-level discount allocated to the line.
  static const saleLines = DashboardTableSpec(
    title: 'Sale Lines',
    endpoint: '/dashboard/tables/sale-lines',
    showDateRangeFilter: true,
    showExport: true,
    columns: [
      TableColumn(
        label: 'Date & Time',
        width: 150,
        jsonKey: 'date_time',
        kind: TableValueKind.dateTime,
      ),
      TableColumn(label: 'Receipt No.', width: 140, jsonKey: 'voucher_no'),
      TableColumn(label: 'SKU', width: 100, jsonKey: 'sku'),
      TableColumn(label: 'Item Name', width: 200, jsonKey: 'name', wrap: true),
      TableColumn(
        label: 'Qty',
        width: 70,
        jsonKey: 'quantity',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Unit Price (MMK)',
        width: 130,
        jsonKey: 'unit_price',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Discount (MMK)',
        width: 120,
        jsonKey: 'discount',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Line Total (MMK)',
        width: 140,
        jsonKey: 'line_total',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(label: 'Payment Method', width: 130, jsonKey: 'pay_method'),
      TableColumn(label: 'Cashier / Staff', width: 140, jsonKey: 'user'),
    ],
  );

  /// Most bought and least bought share every column, so they share a spec and
  /// differ only by the `direction` query parameter.
  static const bought = DashboardTableSpec(
    title: 'Most Bought',
    endpoint: '/dashboard/tables/bought-products',
    note: 'Last 30 days.',
    columns: [
      TableColumn(label: 'Product Name', width: 240, jsonKey: 'name'),
      TableColumn(
        label: 'Bought Stock',
        width: 120,
        jsonKey: 'bought_stock',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Price Per 1',
        width: 130,
        jsonKey: 'unit_price',
        align: TableColumnAlign.right,
        kind: TableValueKind.currency,
      ),
      TableColumn(
        label: 'Total Price',
        width: 140,
        jsonKey: 'total_price',
        align: TableColumnAlign.right,
        kind: TableValueKind.currency,
      ),
    ],
  );

  static DashboardTableSpec get leastBought => DashboardTableSpec(
    title: 'Least Bought',
    endpoint: DashboardTables.bought.endpoint,
    note: DashboardTables.bought.note,
    columns: DashboardTables.bought.columns,
  );

  /// No bought: product name, how long it has sat idle, and how much is left.
  /// Price, category and creator are deliberately absent: they do not help
  /// decide which dead stock to clear.
  static const noBought = DashboardTableSpec(
    title: 'No Bought',
    endpoint: '/dashboard/tables/no-bought-products',
    columns: [
      TableColumn(label: 'Product Name', width: 240, jsonKey: 'name'),
      TableColumn(
        label: 'Days Idle',
        width: 110,
        jsonKey: 'days_idle',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Stock',
        width: 100,
        jsonKey: 'stock',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
    ],
  );
}

/// The four tables drawn inline on the dashboard, each a narrow slice of the
/// full table it links to.
///
/// A preview cannot reuse the full spec: the full specs are sized for a
/// horizontal scroll view with every column on screen, while a preview sits in
/// half a row and would rather drop a column than scroll. So each entry here
/// keeps only the columns the design shows and states its own widths; "View
/// all" still opens the full spec from [DashboardTables], with the full column
/// set.
class DashboardTablePreviews {
  const DashboardTablePreviews._();

  static const lowStockItems = DashboardTableSpec(
    title: 'Low Stock Items',
    endpoint: '/dashboard/tables/stock',
    columns: [
      TableColumn(label: 'Product Name', width: 200, jsonKey: 'name'),
      TableColumn(label: 'Category', width: 120, jsonKey: 'category'),
      TableColumn(
        label: 'Stock',
        width: 64,
        jsonKey: 'stock',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
    ],
    showThumbnail: true,
  );

  /// The risk matrix answers the same three questions the chart labels do:
  /// name, days idle, and how much stock is tied up.
  static const productsNotSold = DashboardTableSpec(
    title: 'Products Not Sold',
    endpoint: '/dashboard/tables/no-bought-products',
    columns: [
      TableColumn(label: 'Product Name', width: 200, jsonKey: 'name'),
      TableColumn(
        label: 'Days Idle',
        width: 96,
        jsonKey: 'days_idle',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Stock',
        width: 72,
        jsonKey: 'stock',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
    ],
  );

  static const recentSales = DashboardTableSpec(
    title: 'Recent Sales',
    endpoint: '/dashboard/tables/sales',
    columns: [
      TableColumn(
        label: 'Date',
        width: 100,
        jsonKey: 'date',
        kind: TableValueKind.date,
      ),
      TableColumn(
        label: 'Items',
        width: 64,
        jsonKey: 'product_count',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Total',
        width: 110,
        jsonKey: 'price',
        align: TableColumnAlign.right,
        kind: TableValueKind.currency,
      ),
      TableColumn(label: 'Payment', width: 96, jsonKey: 'pay_method'),
    ],
  );

  static const recentProducts = DashboardTableSpec(
    title: 'Recent Products',
    endpoint: '/dashboard/tables/products',
    columns: [
      TableColumn(label: 'Product Name', width: 180, jsonKey: 'name'),
      TableColumn(label: 'Category', width: 104, jsonKey: 'category'),
      TableColumn(
        label: 'Stock',
        width: 64,
        jsonKey: 'stock',
        align: TableColumnAlign.right,
        kind: TableValueKind.number,
      ),
      TableColumn(
        label: 'Added Date',
        width: 110,
        jsonKey: 'created_at',
        kind: TableValueKind.date,
      ),
    ],
  );

  /// How many rows each preview fetches. Five is what the design shows and
  /// what fits above a fold without the card growing taller than the chart
  /// beside it. The dead-stock risk matrix is the exception: it has to see the
  /// whole unsold set to plot the quadrant, so it asks for the full page.
  static const int rowsPerPage = 5;

  /// How many rows the Bubble Risk Matrix draws. The backend clamps a page
  /// request at 100, which is comfortably above the dashboard's own preview
  /// slice for the other cards and enough for the quadrant to stay readable.
  static const int riskMatrixRowsPerPage = 100;

  /// The requests behind [tablePreviews] on the view model, keyed the way the
  /// screen looks them up. `low: 1` is the same flag the Low Stock "View all"
  /// link sends, so the preview and the screen behind it show the same rows.
  static const List<
    ({String key, String endpoint, Map<String, dynamic> query, int perPage})
  >
  requests = [
    (
      key: 'lowStockItems',
      endpoint: '/dashboard/tables/stock',
      query: <String, dynamic>{'low': 1},
      perPage: rowsPerPage,
    ),
    (
      key: 'productsNotSold',
      endpoint: '/dashboard/tables/no-bought-products',
      query: <String, dynamic>{},
      perPage: riskMatrixRowsPerPage,
    ),
    (
      key: 'recentSales',
      endpoint: '/dashboard/tables/sales',
      query: <String, dynamic>{},
      perPage: rowsPerPage,
    ),
    (
      key: 'recentProducts',
      endpoint: '/dashboard/tables/products',
      query: <String, dynamic>{},
      perPage: rowsPerPage,
    ),
  ];
}
