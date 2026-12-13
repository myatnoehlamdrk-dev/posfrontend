import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/dashboard/domain/entities/bi_table_page.dart';
import 'package:posfrontend/features/dashboard/domain/repositories/date_bi_repository.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/date_bi_view_model.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/date_bi_table.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';

class _FakeDateRepository implements DateBiRepository {
  static final List<Map<String, String>> _rows = [
    {
      'date': '2026-11-30',
      'totalSales': '1,244,000',
      'transactions': '17',
      'units': '18',
      'customers': '',
      'aov': '73,176',
      'profit': '361,700',
      'gross': '1,244,000',
      'discounts': '0',
      'tax': '',
      'net': '1,244,000',
      'totalProduct': '36',
      'totalSoldCount':
          '{"Lotion":6,"Screenshot Demo Product":4,"T Shirt":3,'
          '"Elastic Wire":2,"Gold Wire Shaped Earrings":1,'
          '"Vegetable Cup":1,"Joseph Bread":1}',
      'bestSeller': 'Lotion · 6 units',
      'topRevenue': 'Gold Wire Shaped Earrings · 990,000',
      'lowestSeller': 'Tie · 4 products at 1 unit',
      'productsSold': '7',
      'newProducts': '',
      'newCustomers': '',
      'returningCustomers': '',
      'topCustomerGroup': '',
      'topLocation': '',
      'avgQty': '1.06',
      'cashTxns': '17',
      'mobileTxns': '0',
      'cardTxns': '0',
      'pendingPayments': '',
      'failedPayments': '',
      'lowStock': '',
      'outOfStock': '',
      'restocked': '',
      'restockedQty': '',
      'adjustment': '',
      'returnedTxns': '',
      'returnedProducts': '',
      'refundAmount': '',
      'dailyExpenses': '',
      'transportExpenses': '',
      'netDailyProfit': '361,700',
    },
  ];

  @override
  Future<BiTablePage> fetchPage({int page = 1, int perPage = 25}) async {
    return BiTablePage(rows: _rows, page: 1, lastPage: 1, total: _rows.length);
  }

  @override
  Future<List<Map<String, String>>> fetchAllRows() async => _rows;
}

Widget _app(DateBiViewModel viewModel) {
  return MaterialApp(
    theme: ThemeData(extensions: const [AppPalette.light]),
    home: Scaffold(body: DateBiTable(viewModel: viewModel)),
  );
}

void main() {
  testWidgets('renders the live day row in the seven groups', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final viewModel = DateBiViewModel(repository: _FakeDateRepository());
    await tester.pumpWidget(_app(viewModel));
    await tester.pumpAndSettle();

    expect(find.text('2026-11-30'), findsOneWidget);
    expect(find.text('Lotion · 6 units'), findsOneWidget);
    expect(find.text('Gold Wire Shaped Earrings · 990,000'), findsOneWidget);
    expect(find.text('73,176'), findsOneWidget);
    expect(find.text('36'), findsOneWidget);
    expect(find.textContaining('"Lotion":6'), findsOneWidget);
    expect(find.text('Cash Revenue'), findsNothing);
    expect(find.text('Digital Payment Revenue'), findsNothing);
    expect(find.text('39 metrics · 1 days'), findsOneWidget);
  });

  testWidgets('offers PDF and Excel export', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final viewModel = DateBiViewModel(repository: _FakeDateRepository());
    await tester.pumpWidget(_app(viewModel));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Excel'), findsOneWidget);
  });
}
