import 'bi_table_repository.dart';

/// Supplies the rows behind the Date perspective of Business Intelligence.
///
/// One row is one selling day. `/dashboard/tables/daily-sales` owns the day's
/// money, quantity and profit; the receipt lines fill in that day's product
/// winners and the cash/digital split. Fields the POS does not collect
/// (customer identity, tax, payment status, returns, day-level expenses,
/// historical stock) stay blank rather than being invented.
abstract class DateBiRepository implements BiTableRepository {}
