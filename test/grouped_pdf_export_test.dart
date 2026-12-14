import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/presentation/services/product_bi_export.dart';

TableColumn _col(String key, String label, {bool number = false}) =>
    TableColumn(
      label: label,
      jsonKey: key,
      width: 100,
      kind: number ? TableValueKind.number : TableValueKind.text,
    );

void main() {
  test('grouped sale pdf builds with many rows', () async {
    final rows = [
      for (var i = 0; i < 40; i++)
        DashboardTableRow({
          'id': '$i',
          'invoice': 'INV-$i',
          'date': '2026-11-30',
          'time': '13:22',
          'cashier': 'Myat Noe Hla',
          'products':
              'Gold Wire Shaped Earrings x1, Lotion x6, Elastic Wire x2, '
              'Screenshot Demo Product x4, T Shirt x3, Vegetable Cup x1, '
              'Joseph Bread x1',
          'quantity': 1,
          'lineCount': 2,
          'avgUnitPrice': 5000,
          'subtotal': 5000,
          'discount': 0,
          'tax': '',
          'total': 5000,
          'cogs': '',
          'profit': '',
          'customerName': '',
          'customerId': '',
          'customerGroup': '',
          'location': '',
          'paymentMethod': 'Cash',
          'paymentStatus': '',
          'aov': 5000,
          'growth': '',
          'returnRate': '',
        }),
    ];

    final bytes = await ProductBiExport.buildPdf(
      title: 'Sale Intelligence',
      periodLabel: 'All time',
      identityColumns: [
        _col('id', 'Sale ID', number: true),
        _col('invoice', 'Invoice No.'),
      ],
      sections: [
        ProductBiSection(
          label: 'Transaction',
          columns: [
            _col('date', 'Date'),
            _col('time', 'Time'),
            _col('cashier', 'Cashier'),
            _col('products', 'Products'),
          ],
        ),
        ProductBiSection(
          label: 'Product',
          columns: [
            _col('quantity', 'Items', number: true),
            _col('lineCount', 'Lines', number: true),
            _col('avgUnitPrice', 'Average Unit Price', number: true),
          ],
        ),
        ProductBiSection(
          label: 'Financial',
          columns: [
            _col('subtotal', 'Subtotal', number: true),
            _col('discount', 'Discount', number: true),
            _col('tax', 'Tax', number: true),
            _col('total', 'Total', number: true),
            _col('cogs', 'COGS', number: true),
            _col('profit', 'Profit', number: true),
          ],
        ),
        ProductBiSection(
          label: 'Customer',
          columns: [
            _col('customerName', 'Customer Name'),
            _col('customerId', 'Customer ID'),
            _col('customerGroup', 'Customer Group'),
            _col('location', 'Location'),
          ],
        ),
        ProductBiSection(
          label: 'Payment',
          columns: [
            _col('paymentMethod', 'Payment Method'),
            _col('paymentStatus', 'Payment Status'),
          ],
        ),
        ProductBiSection(
          label: 'Performance',
          columns: [
            _col('aov', 'Average Order Value', number: true),
            _col('growth', 'Sales Growth'),
            _col('returnRate', 'Return Rate', number: true),
          ],
        ),
      ],
      rows: rows,
    );

    final text = String.fromCharCodes(bytes);
    final pages = RegExp(r'/Type\s*/Page[^s]').allMatches(text).length;
    // ignore: avoid_print
    print('grouped sale pdf pages: $pages');
    expect(bytes, isNotEmpty);
    expect(pages, lessThan(40));
  });
}
