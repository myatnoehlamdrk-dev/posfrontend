import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_tables.dart';
import 'package:posfrontend/features/dashboard/presentation/services/dashboard_table_export.dart';

TableColumn _col(
  String key,
  String label,
  double width, {
  bool number = false,
}) => TableColumn(
  label: label,
  jsonKey: key,
  width: width,
  kind: number ? TableValueKind.number : TableValueKind.text,
);

void main() {
  test('sale pdf builds with the real column widths and 120 rows', () async {
    final columns = [
      _col('id', 'Sale ID', 100),
      _col('invoice', 'Invoice No.', 160),
      _col('date', 'Date', 110),
      _col('time', 'Time', 80),
      _col('cashier', 'Cashier', 150),
      _col('products', 'Products Sold', 300),
      _col('quantity', 'Quantity', 90, number: true),
      _col('lineCount', 'Line Count', 100, number: true),
      _col('avgUnitPrice', 'Average Unit Price', 150, number: true),
      _col('subtotal', 'Subtotal', 130, number: true),
      _col('discount', 'Discount', 110, number: true),
      _col('tax', 'Tax', 90, number: true),
      _col('total', 'Total Amount', 140, number: true),
      _col('cogs', 'COGS', 120, number: true),
      _col('profit', 'Profit', 120, number: true),
      _col('customerName', 'Customer Name', 150),
      _col('customerId', 'Customer ID', 110),
      _col('customerGroup', 'Customer Group', 140),
      _col('location', 'Location', 150),
      _col('paymentMethod', 'Payment Method', 140),
      _col('paymentStatus', 'Payment Status', 130),
      _col('aov', 'Average Order Value', 160, number: true),
      _col('growth', 'Sales Growth (%)', 140),
      _col('returnRate', 'Return Rate', 110),
    ];

    final rows = [
      for (var i = 0; i < 120; i++)
        DashboardTableRow({
          'id': '$i',
          'invoice': 'INV-$i',
          'date': '2026-11-30',
          'time': '13:22',
          'cashier': 'Myat Noe Hla',
          'products': i == 0
              ? 'Screenshot Demo Product x1, Myat x1, Trousers x1, T Shirt x1, '
                    'Elastic Wire x1, Joseph Bread x1, Vegetable Cup x1, Lotion x1, '
                    'Party Sandwich x1, Italian Cuisine x2'
              : 'T Shirt x1, Lotion x2',
          'quantity': 18,
          'lineCount': 7,
          'avgUnitPrice': 69111,
          'subtotal': 1244000,
          'discount': 0,
          'tax': '',
          'total': 1244000,
          'cogs': '',
          'profit': '',
          'customerName': '',
          'customerId': '',
          'customerGroup': '',
          'location': '',
          'paymentMethod': 'Cash',
          'paymentStatus': '',
          'aov': 1244000,
          'growth': '',
          'returnRate': '',
        }),
    ];

    final bytes = await DashboardTableExport.build(
      format: ReportFormat.pdf,
      spec: DashboardTableSpec(
        title: 'Sale Intelligence',
        endpoint: '',
        columns: columns,
      ),
      headers: [for (final column in columns) column.label],
      rows: rows,
      title: 'Sale Intelligence',
      periodLabel: 'All time',
    );

    final text = String.fromCharCodes(bytes);
    final pages = RegExp(r'/Type\s*/Page[^s]').allMatches(text).length;
    // ignore: avoid_print
    print('sale pdf pages: $pages');
    expect(bytes, isNotEmpty);
    expect(pages, lessThan(20));
  });
}
