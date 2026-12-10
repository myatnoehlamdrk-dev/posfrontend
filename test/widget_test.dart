import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/main.dart';

void main() {
  testWidgets('SmartPos app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.byType(MyApp), findsOneWidget);
    final app = tester.widget<MaterialApp>(
      find.byType(MaterialApp).first,
    );
    expect(app.title, 'SmartPos');
  });
}
