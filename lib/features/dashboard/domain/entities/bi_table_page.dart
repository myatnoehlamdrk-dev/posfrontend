/// One page of Business Intelligence rows plus the paging metadata the table
/// needs to know whether another page exists.
///
/// The three perspectives are assembled from different endpoints, but the
/// tables scroll the same way, so they share this shape instead of each view
/// model inventing its own counters.
class BiTablePage {
  final List<Map<String, String>> rows;
  final int page;
  final int lastPage;
  final int total;

  const BiTablePage({
    required this.rows,
    this.page = 1,
    this.lastPage = 1,
    this.total = 0,
  });

  bool get hasMore => page < lastPage;

  static const BiTablePage empty = BiTablePage(rows: []);
}
