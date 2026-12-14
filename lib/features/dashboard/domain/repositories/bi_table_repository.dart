import '../entities/bi_table_page.dart';

/// The paging contract shared by the Product, Sale and Date perspectives.
///
/// Each implementation knows how to turn one page of its source (the product
/// list, the sales table, the daily report) into table rows, and how to fetch
/// every page for an export. The table only sees this contract, so adding lazy
/// loading to a fourth perspective would not touch the widgets.
abstract class BiTableRepository {
  /// Rows for [page], using the source's own pagination metadata.
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25});

  /// Every row for the current report, used by PDF/Excel export so a lazy
  /// table never exports only the pages the user happened to scroll.
  Future<List<Map<String, String>>> fetchAllRows();
}
