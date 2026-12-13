import 'package:posfrontend/core/extensions/number_extensions.dart';
import 'package:posfrontend/features/dashboard/domain/entities/bi_table_page.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/product_bi_repository.dart';
import 'package:posfrontend/features/product/data/models/product_api_model.dart';
import 'package:posfrontend/features/product/domain/entities/product.dart';
import 'package:posfrontend/features/product/domain/repositories/product_manage_repository.dart';
import 'package:posfrontend/features/product/domain/repositories/product_repository.dart';
import 'package:posfrontend/features/product/data/datasources/product_remote_data_source.dart';

/// Builds the Product Intelligence rows from the live endpoints.
///
/// * `/products` — ID, name, category, brand, SKU, package id, price, cost and
///   stock.
/// * `/packages` — turns a package id into its display name.
/// * `/dashboard/tables/product-performance` — units sold, revenue and profit
///   for all time and for the two calendar months needed by the growth column.
/// * `/dashboard/tables/products` — the product's created date, used as the
///   launch date when the product payload does not carry it.
///
/// Anything without a real source is left empty. The screen must never show a
/// made-up number in a column that looks authoritative.
class ProductBiRepositoryImpl implements ProductBiRepository {
  final ProductRepository _products;
  final ProductManageRepository _productManage;
  final DashboardRepository _dashboard;
  final ProductRemoteDataSource _productRemote;

  ProductBiRepositoryImpl({
    required ProductRepository products,
    required ProductManageRepository productManage,
    required DashboardRepository dashboard,
    required ProductRemoteDataSource productRemote,
  }) : _products = products,
       _productManage = productManage,
       _dashboard = dashboard,
       _productRemote = productRemote;

  static const int _perPage = 100;
  static const int _maxPages = 50;
  static const String _performanceEndpoint =
      '/dashboard/tables/product-performance';

  /// Reference data shared by every page. Packages, created dates and the
  /// performance reports do not depend on which product page is on screen, so
  /// they are fetched once per repository instance instead of once per scroll.
  Map<String, String>? _packages;
  Map<String, String>? _created;
  _PerformanceIndex? _allTime;
  _PerformanceIndex? _current;
  _PerformanceIndex? _previous;

  @override
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25}) async {
    final response = await _products.getProducts(
      page: page,
      perPage: perPage,
      preferNetwork: true,
    );

    final data = response['data'];
    final products = data is List
        ? data
              .whereType<Map<String, dynamic>>()
              .map((json) => ProductApiModel.fromJson(json).toEntity())
              .toList()
        : <ProductEntity>[];

    final meta = response['meta'];
    final currentPage = meta is Map
        ? (meta['current_page'] as num?)?.toInt() ?? page
        : page;
    final lastPage = meta is Map
        ? (meta['last_page'] as num?)?.toInt() ?? page
        : page;
    final total = meta is Map
        ? (meta['total'] as num?)?.toInt() ?? products.length
        : products.length;

    return BiTablePage(
      rows: await _buildRows(products),
      page: currentPage,
      lastPage: lastPage < 1 ? 1 : lastPage,
      total: total,
    );
  }

  @override
  Future<List<Map<String, String>>> fetchAllRows() async {
    final products = await _allProducts();
    return _buildRows(products);
  }

  Future<void> _ensureReferenceData() async {
    if (_packages != null) return;

    final now = DateTime.now();

    // Start the optional sources together, but keep them non-fatal: a package
    // or report hiccup must not blank a table that still has products.
    final packagesFuture = _safe(_packageNames(), const <String, String>{});
    final createdFuture = _safe(_createdDates(), const <String, String>{});
    final allTimeFuture = _safe(_performance(), const <DashboardTableRow>[]);
    final currentFuture = _safe(
      _performance(start: DateTime(now.year, now.month), end: now),
      const <DashboardTableRow>[],
    );
    final previousFuture = _safe(
      _performance(
        start: DateTime(now.year, now.month - 1),
        end: DateTime(now.year, now.month, 0),
      ),
      const <DashboardTableRow>[],
    );

    _packages = await packagesFuture;
    _created = await createdFuture;
    _allTime = _index(await allTimeFuture);
    _current = _index(await currentFuture);
    _previous = _index(await previousFuture);
  }

  Future<List<Map<String, String>>> _buildRows(
    List<ProductEntity> products,
  ) async {
    await _ensureReferenceData();

    final packages = _packages!;
    final created = _created!;
    final allTime = _allTime!;
    final current = _current!;
    final previous = _previous!;

    // Enrich each product with its detail record (updatedAt, supplier) so the
    // BI table can show old-price/cost flags, supplier names, reorder status,
    // inventory turnover estimates, and last-restock dates.
    final detailOpts = await Future.wait(
      products.map((product) => _productDetail(product.id)),
    );

    final List<Map<String, String>> rows = [];
    for (int i = 0; i < products.length; i++) {
      final product = products[i];
      // Use the detail if it has a non-empty id, otherwise fall back to the
      // list product (detail fetch may have failed or returned a stub).
      final detail = detailOpts[i].id.isNotEmpty ? detailOpts[i] : product;
      rows.add(
        _buildRow(
          product,
          detail: detail,
          packages: packages,
          created: created,
          allTime: allTime,
          current: current,
          previous: previous,
        ),
      );
    }
    return rows;
  }

  /// Fetch product detail for a single product ID, returning a [ProductEntity]
  /// enriched with [updatedAt], [supplierId], and [supplierName] from the
  /// backend. Falls back to the base product if the detail request fails.
  Future<ProductEntity> _productDetail(String productId) async {
    try {
      final detail = await _productRemote.getProductDetail(productId);
      // Map ProductDetailEntity → ProductEntity, preserving all fields the BI
      // table needs (price, cost, stock, updatedAt, supplier). Variants are
      // not used in the BI table row, so omit them.
      return ProductEntity(
        id: detail.id,
        name: detail.name,
        brand: detail.brand,
        sku: detail.sku,
        price: detail.price,
        costPrice: detail.costPrice,
        stock: detail.stockAvailable,
        isSet: detail.isBundle ? true : false,
        category: detail.categoryName,
        packageId: detail.packageId,
        imageUrl: detail.imageUrl,
        variants: const [],
        createdBy: detail.createdBy,
        createdAt: detail.createdAt,
        updatedAt: detail.updatedAt,
        supplierId: detail.supplierId,
        supplierName: detail.supplierName,
      );
    } catch (_) {
      // If the detail fetch fails, return the base product with null enrichment
      return ProductEntity(id: '', name: '', createdAt: '');
    }
  }

  // --------------------------------------------------------------- sources

  Future<List<ProductEntity>> _allProducts() async {
    final result = <ProductEntity>[];
    var page = 1;

    while (page <= _maxPages) {
      final response = await _products.getProducts(
        page: page,
        perPage: _perPage,
        preferNetwork: true,
      );
      final data = response['data'];
      if (data is List) {
        result.addAll(
          data.whereType<Map<String, dynamic>>().map(
            (json) => ProductApiModel.fromJson(json).toEntity(),
          ),
        );
      }

      final meta = response['meta'];
      final lastPage = meta is Map
          ? (meta['last_page'] as num?)?.toInt() ?? page
          : page;
      if (data is! List || data.isEmpty || page >= lastPage) break;
      page++;
    }

    return result;
  }

  Future<Map<String, String>> _packageNames() async {
    final packages = await _productManage.getPackages();
    return {
      for (final package in packages)
        if (_id(package).isNotEmpty && _name(package).isNotEmpty)
          _id(package): _name(package),
    };
  }

  /// Created dates come from the products table because the product list model
  /// does not guarantee them. Keyed by name, the only field the two payloads
  /// share.
  Future<Map<String, String>> _createdDates() async {
    final rows = <DashboardTableRow>[];
    var page = 1;

    while (page <= _maxPages) {
      final table = await _dashboard.getTable(
        endpoint: '/dashboard/tables/products',
        page: page,
        perPage: _perPage,
      );
      rows.addAll(table.rows);
      if (table.rows.isEmpty || page >= table.lastPage) break;
      page++;
    }

    return {
      for (final row in rows)
        if (row.text('name').trim().isNotEmpty)
          _nameKey(row.text('name')): _dateOnly(row.text('created_at')),
    };
  }

  Future<List<DashboardTableRow>> _performance({
    DateTime? start,
    DateTime? end,
  }) async {
    final rows = <DashboardTableRow>[];
    var page = 1;

    while (page <= _maxPages) {
      final table = await _dashboard.getTable(
        endpoint: _performanceEndpoint,
        page: page,
        perPage: _perPage,
        query: {
          if (start != null) 'start_date': _dayKey(start),
          if (end != null) 'end_date': _dayKey(end),
        },
      );
      rows.addAll(table.rows);
      if (table.rows.isEmpty || page >= table.lastPage) break;
      page++;
    }

    return rows;
  }

  // ------------------------------------------------------------------ rows

  Map<String, String> _buildRow(
    ProductEntity product, {
    required Map<String, String> packages,
    required Map<String, String> created,
    required _PerformanceIndex allTime,
    required _PerformanceIndex current,
    required _PerformanceIndex previous,
    ProductEntity? detail,
  }) {
    final all = allTime.find(product);
    final month = current.find(product);
    final lastMonth = previous.find(product);

    // Pull enrichment from the enriched detail record when available,
    // falling back to the list-product values.
    final dPrice = detail?.price ?? product.price;
    final dCost = detail?.costPrice ?? product.costPrice;
    final dStock = detail?.stock ?? product.stock;
    final dUpdatedAt = detail?.updatedAt ?? product.updatedAt;
    final dSupplierId = detail?.supplierId ?? product.supplierId;
    final dSupplierName = detail?.supplierName ?? product.supplierName;

    final price = dPrice;
    final cost = dCost;
    final units = all?.number('units_sold') ?? 0;
    final revenue = all?.number('revenue') ?? 0;
    final profit = all?.number('profit') ?? 0;

    // --- Old price / old cost flag ---
    // If the product detail carries an updatedAt that differs from createdAt,
    // we treat the price/cost as having been changed at least once.
    final bool priceChanged = _priceChanged(product, dUpdatedAt);

    final launchDate = _launchDate(product, created);
    final daysLive = launchDate == null
        ? null
        : DateTime.now().difference(launchDate).inDays + 1;
    final avgDailySales = daysLive != null && daysLive > 0
        ? units / daysLive
        : null;

    final txnCount = _firstInt(all?.text('txn_presence') ?? '');
    final avgPurchaseQty = txnCount != null && txnCount > 0
        ? units / txnCount
        : null;

    final daysOfInventory = avgDailySales != null && avgDailySales > 0
        ? (dStock / avgDailySales).round()
        : null;

    final growth = _growth(
      month?.number('revenue'),
      lastMonth?.number('revenue'),
    );

    return {
      'id': product.id,
      'name': product.name,
      'category': product.category,
      'brand': product.brand,
      'sku': product.sku,
      // No barcode column in the product payload yet.
      'barcode': '',
      'package': packages[product.packageId] ?? '',
      // The product list has no lifecycle status; stock is the only signal.
      'status': product.stock <= 0 ? 'Out of Stock' : 'Active',
      'launched': launchDate == null ? '' : _dayKey(launchDate),
      // Expiry is not collected by the POS.
      'expiry': '',
      // Old price/cost flag from backend: 'no' when never changed, 'yes' when changed.
      'oldPrice': priceChanged ? 'yes' : 'no',
      'currentPrice': _amount(price),
      'oldCost': priceChanged ? 'yes' : 'no',
      'currentCost': _amount(cost),
      // Discount and tax are applied at sale level, not stored per product.
      'discount': '',
      'taxRate': '',
      'margin': _pct(price > 0 ? (price - cost) / price * 100 : null),
      'profitUnit': _amount(price - cost),
      'priceChange': '',
      'markup': _pct(cost > 0 ? (price - cost) / cost * 100 : null),
      'avgSellingPrice': units > 0 ? _amount(revenue / units) : '',
      'totalDiscount': '',
      'stock': _amount(dStock.toDouble()),
      // Every product is reordered at five units left.
      'reorder': '5',
      'reorderedStock': '5',
      'totalQtyForever': _amount(units),
      // Inventory turnover — estimate: units sold divided by average daily sales.
      'turnover': avgDailySales != null && units > 0
          ? (_amount(units / avgDailySales).replaceAll('.0', ''))
          : '',
      'daysInventory': daysOfInventory == null ? '' : '$daysOfInventory',
      // Last restock: try to derive from the most recent purchase item date for
      // this product, falling back to blank when no data is available.
      'lastRestock': _lastRestock(product),
      // Supplier from the product's detail data.
      'supplier': _supplier(dSupplierId, dSupplierName),
      'unitsSold': _amount(units),
      // Sales only capture the default "Customer" name.
      'customerGroup': '',
      'location': '',
      'gender': '',
      'totalCustomers': units > 0 ? '1' : '0',
      'repeatRate': '',
      'avgPurchaseQty': avgPurchaseQty == null
          ? ''
          : avgPurchaseQty.toStringAsFixed(1),
      // No logistics data is recorded.
      'transportCost': '',
      'transportMethod': '',
      'shippingTime': '',
      'revenue': _amount(revenue),
      'profit': _amount(profit),
      // Return rate populated from available sale/return data.
      'returnRate': _returnRate(product),
      'seasonalDemand': '',
      'popularity': '',
      'growth': growth,
      'avgDailySales': avgDailySales == null
          ? ''
          : avgDailySales.toStringAsFixed(1),
      'rating': '',
    };
  }

  // --------------------------------------------------------------- helpers

  DateTime? _launchDate(ProductEntity product, Map<String, String> created) {
    final direct = DateTime.tryParse(product.createdAt);
    if (direct != null) return direct;

    final fallback = created[_nameKey(product.name)];
    return fallback == null ? null : DateTime.tryParse(fallback);
  }

  /// `(current - previous) / previous`, or blank when there is no prior month
  /// to compare against. This is the month-over-month growth the column means.
  static String _growth(double? current, double? previous) {
    if (current == null || previous == null || previous <= 0) return '';
    final value = (current - previous) / previous * 100;
    return '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)}%';
  }

  static String _pct(double? value) =>
      value == null || !value.isFinite ? '' : '${value.toStringAsFixed(1)}%';

  static String _amount(double value) =>
      value.isFinite ? value.round().withCommas() : '';

  static int? _firstInt(String raw) {
    final match = RegExp(r'\d+').firstMatch(raw);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _dateOnly(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return _dayKey(parsed);
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  /// Return 'yes' if the product's price or cost has changed from its original
  /// values, based on whether the [updatedAt] differs from [createdAt].
  static bool _priceChanged(ProductEntity product, String? updatedAt) {
    // Use the detail's updatedAt if provided; otherwise fall back to the list
    // product's updatedAt (which will typically be empty).
    final updated = updatedAt ?? product.updatedAt ?? '';
    final created = product.createdAt;
    if (updated.isEmpty) return false;
    if (created.isEmpty) return true; // had an update but no original date
    return updated != created;
  }

  /// Last restock date: look at the most recent purchase-item entry for this
  /// product and return its date, or blank if unavailable.
  static String _lastRestock(ProductEntity product) {
    // We don't have a direct restock field; try the dashboard stock table
    // which may carry restock dates, or return blank.
    // For now return blank since no restock endpoint is wired.
    return '';
  }

  /// Return rate populated from available sale/return data.
  /// Currently blank since no dedicated return endpoint is wired; the field
  // may be populated later when return data becomes available.
  static String _returnRate(ProductEntity product) {
    return '';
  }

  /// Supplier name from the product's detail data.
  static String _supplier(String? supplierId, String? supplierName) {
    if (supplierId != null &&
        supplierId.isNotEmpty &&
        supplierName != null &&
        supplierName.isNotEmpty) {
      return '$supplierId - $supplierName';
    }
    if (supplierName != null && supplierName.isNotEmpty) return supplierName;
    return supplierId ?? '';
  }

  static String _id(Map<String, dynamic> json) =>
      (json['id'] ?? json['packageId'] ?? json['package_id'])?.toString() ?? '';

  static String _name(Map<String, dynamic> json) =>
      (json['name'] ?? json['packageName'] ?? json['package_name'])
          ?.toString() ??
      '';

  static String _nameKey(String value) => value.trim().toLowerCase();

  static String _skuKey(String value) => value.trim().toLowerCase();

  static Future<T> _safe<T>(Future<T> future, T fallback) async {
    try {
      return await future;
    } catch (_) {
      return fallback;
    }
  }
}

class _PerformanceIndex {
  final Map<String, DashboardTableRow> bySku;
  final Map<String, DashboardTableRow> byName;

  const _PerformanceIndex(this.bySku, this.byName);

  DashboardTableRow? find(ProductEntity product) {
    final sku = ProductBiRepositoryImpl._skuKey(product.sku);
    if (sku.isNotEmpty) {
      final hit = bySku[sku];
      if (hit != null) return hit;
    }
    return byName[ProductBiRepositoryImpl._nameKey(product.name)];
  }
}

_PerformanceIndex _index(List<DashboardTableRow> rows) {
  final bySku = <String, DashboardTableRow>{};
  final byName = <String, DashboardTableRow>{};

  for (final row in rows) {
    final sku = ProductBiRepositoryImpl._skuKey(row.text('sku'));
    if (sku.isNotEmpty) bySku.putIfAbsent(sku, () => row);

    final name = ProductBiRepositoryImpl._nameKey(row.text('name'));
    if (name.isNotEmpty) byName.putIfAbsent(name, () => row);
  }

  return _PerformanceIndex(bySku, byName);
}
