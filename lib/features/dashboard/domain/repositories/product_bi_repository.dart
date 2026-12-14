import 'bi_table_repository.dart';

/// Supplies the rows behind the Product perspective of Business Intelligence.
///
/// The table is deliberately assembled from several sources: the product list
/// owns identity, price, cost and stock; the product-performance report owns
/// units, revenue and profit; the monthly copies of that report are differenced
/// into the month-over-month growth figure. Fields the backend does not collect
/// yet (barcode, expiry, price history, tax/discount, logistics, customer
/// demographics, rating) stay blank rather than being invented.
abstract class ProductBiRepository implements BiTableRepository {}
