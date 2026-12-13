import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/dashboard/domain/entities/bi_table_page.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/bi_table_repository.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/bi_table_view_model.dart';

class _FakeRepository implements BiTableRepository {
  _FakeRepository(this.allRows);

  final List<Map<String, String>> allRows;
  int pageRequests = 0;

  @override
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25}) async {
    pageRequests++;
    final start = (page - 1) * perPage;
    final end = (start + perPage).clamp(0, allRows.length);
    return BiTablePage(
      rows: start >= allRows.length ? const [] : allRows.sublist(start, end),
      page: page,
      lastPage: (allRows.length / perPage).ceil().clamp(1, 999).toInt(),
      total: allRows.length,
    );
  }

  @override
  Future<List<Map<String, String>>> fetchAllRows() async => allRows;
}

List<Map<String, String>> _rows(int count) => [
  for (var i = 0; i < count; i++) {'id': '$i', 'name': 'Row $i'},
];

void main() {
  test('loads one page, then appends pages until the end', () async {
    final repository = _FakeRepository(_rows(60));
    final viewModel = BiTableViewModel(repository: repository);

    await viewModel.load();
    expect(viewModel.rows.length, 25);
    expect(viewModel.hasMore, isTrue);

    await viewModel.loadMore();
    expect(viewModel.rows.length, 50);
    expect(viewModel.hasMore, isTrue);

    await viewModel.loadMore();
    expect(viewModel.rows.length, 60);
    expect(viewModel.hasMore, isFalse);

    // Past the last page the loader must stay put instead of requesting again.
    final requests = repository.pageRequests;
    await viewModel.loadMore();
    expect(repository.pageRequests, requests);
    expect(viewModel.rows.length, 60);
  });

  test('loadAll replaces the slice with every row for filtering', () async {
    final repository = _FakeRepository(_rows(60));
    final viewModel = BiTableViewModel(repository: repository);

    await viewModel.load();
    await viewModel.loadAll();

    expect(viewModel.rows.length, 60);
    expect(viewModel.hasMore, isFalse);
  });

  test('reload starts at page one again', () async {
    final repository = _FakeRepository(_rows(60));
    final viewModel = BiTableViewModel(repository: repository);

    await viewModel.load();
    await viewModel.loadMore();
    expect(viewModel.rows.length, 50);

    await viewModel.load();
    expect(viewModel.rows.length, 25);
    expect(viewModel.hasMore, isTrue);
  });
}
