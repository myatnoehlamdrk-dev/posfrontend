import 'bi_table_repository.dart';

/// Supplies the rows behind the Sale perspective of Business Intelligence.
///
/// One row is one sales transaction, not one receipt line: the perspective
/// answers "which sales made money, how were they paid and who bought them"
/// rather than "which product sold". `/dashboard/tables/sales` owns the
/// transaction identity, its line summary and the payment/cashier fields.
/// Fields the backend does not collect yet (tax, customer identity, payment
/// status, returns) stay blank rather than being invented.
abstract class SaleBiRepository implements BiTableRepository {}
