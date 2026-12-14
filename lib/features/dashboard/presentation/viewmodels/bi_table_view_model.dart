import 'package:posfrontend/core/base/base_view_model.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/bi_table_repository.dart';

/// Drives one Business Intelligence table: first page, scroll-driven
/// load-more, and a full fetch for exports.
///
/// The three perspectives differ only in how a row is built, so they share
/// this state machine. Keeping the page counters here is what lets the tables
/// behave like the Products table instead of downloading every row up front.
class BiTableViewModel extends BaseViewModel {
  /// Small enough that the first screen paints quickly, large enough that a
  /// short report still arrives in one round trip.
  static const int perPage = 25;

  final BiTableRepository _repository;
  final String _errorPrefix;

  List<Map<String, String>> _rows = const [];
  List<Map<String, String>> get rows => _rows;

  int _page = 0;
  int get page => _page;

  int _lastPage = 1;
  int get lastPage => _lastPage;

  int _total = 0;
  int get total => _total;

  bool _isLoadingMore = false;
  bool get isLoadingMore => _isLoadingMore;

  /// True while an export is fetching every page. The table can keep showing
  /// the loaded rows; the export button shows its own spinner.
  bool _isLoadingAll = false;
  bool get isLoadingAll => _isLoadingAll;

  bool get hasMore => _page < _lastPage;

  BiTableViewModel({
    required BiTableRepository repository,
    String errorPrefix = 'Failed to load intelligence rows',
  }) : _repository = repository,
       _errorPrefix = errorPrefix;

  /// Loads page one, replacing anything already on screen.
  Future<void> load() async {
    _page = 0;
    await _fetchFirstPage();
  }

  /// Appends the next page. Safe to call from a scroll listener: it ignores
  /// repeated taps while a request is in flight and stops at the last page.
  Future<void> loadMore() async {
    if (isLoading || _isLoadingMore || _isLoadingAll || !hasMore) return;

    _isLoadingMore = true;
    notifyListeners();

    final result = await runAsync(
      (_) => _repository.fetchPage(page: _page + 1, perPage: perPage),
      showLoading: false,
      errorPrefix: _errorPrefix,
    );

    if (result != null) {
      _rows = [..._rows, ...result.rows];
      _page = result.page;
      _lastPage = result.lastPage < 1 ? 1 : result.lastPage;
      _total = result.total;
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  /// Loads every page into [rows]. The tables call this when a client-side
  /// filter is applied, because filtering only the pages scrolled so far would
  /// silently hide matches.
  Future<void> loadAll() async {
    if (isLoading || _isLoadingAll) return;

    _isLoadingAll = true;
    notifyListeners();

    final result = await runAsync(
      (_) => _repository.fetchAllRows(),
      showLoading: false,
      errorPrefix: _errorPrefix,
    );

    if (result != null) {
      _rows = result;
      _page = 1;
      _lastPage = 1;
      _total = result.length;
    }

    _isLoadingAll = false;
    notifyListeners();
  }

  /// Every row for the current report. Exports use this so a lazy table never
  /// saves only the portion the user scrolled through.
  Future<List<Map<String, String>>> fetchAllRows() =>
      _repository.fetchAllRows();

  Future<void> _fetchFirstPage() async {
    setLoading(true);

    final result = await runAsync(
      (_) => _repository.fetchPage(page: 1, perPage: perPage),
      showLoading: false,
      errorPrefix: _errorPrefix,
    );

    if (result != null) {
      _rows = result.rows;
      _page = result.page;
      _lastPage = result.lastPage < 1 ? 1 : result.lastPage;
      _total = result.total;
    }

    setLoading(false);
    notifyListeners();
  }
}
