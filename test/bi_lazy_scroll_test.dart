import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/dashboard/domain/entities/bi_table_page.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/date_bi_repository.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/date_bi_view_model.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/date_bi_table.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';

class _PagedDateRepository implements DateBiRepository {
  _PagedDateRepository(this.total);

  final int total;
  int pageRequests = 0;

  List<Map<String, String>> _rows(int start, int end) => [
    for (var i = start; i < end; i++)
      {'date': '2026-11-${(i + 1).toString().padLeft(2, '0')}'},
  ];

  @override
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25}) async {
    pageRequests++;
    final start = (page - 1) * perPage;
    final end = (start + perPage).clamp(0, total);
    return BiTablePage(
      rows: start >= total ? const [] : _rows(start, end),
      page: page,
      lastPage: (total / perPage).ceil().clamp(1, 999).toInt(),
      total: total,
    );
  }

  @override
  Future<List<Map<String, String>>> fetchAllRows() async => _rows(0, total);
}

void main() {
  testWidgets('scrolling near the bottom fetches the next page', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repository = _PagedDateRepository(60);
    final viewModel = DateBiViewModel(repository: repository);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: Scaffold(body: DateBiTable(viewModel: viewModel)),
      ),
    );
    await tester.pumpAndSettle();

    expect(viewModel.rows.length, 25);
    expect(repository.pageRequests, 1);

    await tester.dragFrom(const Offset(300, 300), const Offset(0, -2000));
    await tester.pumpAndSettle();

    for (final state in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
      // ignore: avoid_print
      print('axis=${state.position.axis} pixels=${state.position.pixels} max=${state.position.maxScrollExtent}');
    }
    // ignore: avoid_print
    print('requests=${repository.pageRequests} rows=${viewModel.rows.length}');

    expect(viewModel.rows.length, greaterThan(25));
    expect(repository.pageRequests, greaterThan(1));
  });
}
